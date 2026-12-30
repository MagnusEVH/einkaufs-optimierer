// app/lib/core/services/split_calculator.dart
//
// Kosten teilen (Plan „Kosten teilen und Ausgaben“, Schritt B): reine Logik,
// ohne Flutter, ohne Netz. Alle Geräte müssen für denselben Bon auf den Cent
// dasselbe ausrechnen, darum:
// - exakt rechnen (BigInt-Brüche über alle Zeilen), erst am Ende einmal auf
//   Cent runden (größter Rest),
// - Gleichstände über einen festen Hash (FNV-1a) aus Seed + Teilnehmer-ID
//   auflösen, nie über die Reihenfolge der Liste.
//
// Regeln je Zeile:
// - `for` gesetzt (1..n Personen): zu gleichen Teilen auf genau diese.
// - `for` leer:
//   - Pfand und Rabatt folgen dem nächsten Artikel darüber (was der trägt,
//     tragen auch sie; kein Artikel darüber = alle),
//   - Artikel, Leergut, Differenz, Nicht lesbar: alle nach Gewichten. Leergut
//     gehört selten zu dem Artikel, der zufällig darüber steht.
// - Ein ausdrückliches `for` gilt immer, auch bei Pfand & Co.
// - Weicht die Zeilensumme vom Endpreis ab, wird der Rest wie eine
//   Differenzzeile von allen getragen.
// - Negative Zeilen (Rabatt, Leergut) senken die Anteile ihrer Träger.

import 'dart:convert';

import '../models/purchase.dart';
import '../models/settlement.dart';

/// Eine Ausgleichszahlung: [from] zahlt [to] [amountCents].
class Transfer {
  final String from;
  final String to;
  final int amountCents;
  const Transfer(this.from, this.to, this.amountCents);

  @override
  bool operator ==(Object other) =>
      other is Transfer && other.from == from && other.to == to && other.amountCents == amountCents;

  @override
  int get hashCode => Object.hash(from, to, amountCents);

  @override
  String toString() => 'Transfer($from → $to: $amountCents)';
}

class SplitCalculator {
  SplitCalculator._();

  /// Wer welche Zeile trägt, nach den Regeln oben. Leere Menge = alle
  /// (nach Gewichten). Gleich lang wie [lines].
  static List<Set<String>> effectiveFor(List<PurchaseLine> lines) {
    final out = <Set<String>>[];
    Set<String> lastArticle = const {};
    for (final l in lines) {
      Set<String> eff;
      if (l.forParticipants.isNotEmpty) {
        eff = l.forParticipants;
      } else if (l.kind == LineKind.pfand || l.kind == LineKind.rabatt) {
        eff = lastArticle;
      } else {
        eff = const {};
      }
      if (l.kind == LineKind.artikel) lastArticle = eff;
      out.add(eff);
    }
    return out;
  }

  /// Anteile je Teilnehmer in Cent. Summe == [totalCents] exakt.
  ///
  /// - [participants]: alle, die „alle“ umfasst (Gruppenmitglieder des Bons).
  /// - [weights]: Gewicht je Teilnehmer für geteilte Zeilen; null oder alles 0
  ///   = gleich. Fehlt ein Teilnehmer in [weights], hat er Gewicht 0.
  /// - [tieBreakSeed]: z. B. die Einkaufs-ID; löst Cent-Gleichstände stabil auf.
  ///
  /// Ergebnis enthält jeden aus [participants] (auch mit 0) und zusätzlich jede
  /// ID aus `for` (z. B. ausgetretene Mitglieder). Gibt es niemanden (keine
  /// Teilnehmer und kein `for`), ist das Ergebnis leer.
  static Map<String, int> computeShares({
    required List<PurchaseLine> lines,
    required int totalCents,
    required List<String> participants,
    Map<String, num>? weights,
    required String tieBreakSeed,
  }) {
    final eff = effectiveFor(lines);

    // Alle beteiligten IDs
    final ids = <String>{...participants};
    for (final s in eff) {
      ids.addAll(s);
    }
    if (ids.isEmpty) return {};

    // Gewichte für „alle“ als ganze Zahlen (Tausendstel)
    final shareBase = participants.isNotEmpty ? participants.toSet() : eff.expand((s) => s).toSet();
    var allWeights = <String, int>{
      for (final p in shareBase) p: weights == null ? 1 : _scaledWeight(weights[p]),
    };
    if (allWeights.values.every((w) => w == 0)) {
      allWeights = {for (final p in shareBase) p: 1};
    }

    // Gruppen: (Gewichte, Cent). Zeilen und Rest zum Endpreis.
    final groups = <(Map<String, int>, int)>[];
    var linesSum = 0;
    for (var i = 0; i < lines.length; i++) {
      final c = lines[i].lineCents;
      linesSum += c;
      if (c == 0) continue;
      final s = eff[i];
      groups.add((s.isEmpty ? allWeights : {for (final p in s) p: 1}, c));
    }
    final residual = totalCents - linesSum;
    if (residual != 0) groups.add((allWeights, residual));

    // Gemeinsamer Nenner D = kgV aller Gewichtssummen
    var d = BigInt.one;
    for (final (w, _) in groups) {
      final sum = BigInt.from(w.values.fold<int>(0, (a, b) => a + b));
      d = _lcm(d, sum);
    }

    // Exakte Anteile in 1/D Cent
    final exact = <String, BigInt>{for (final p in ids) p: BigInt.zero};
    for (final (w, cents) in groups) {
      final sum = BigInt.from(w.values.fold<int>(0, (a, b) => a + b));
      final unit = BigInt.from(cents) * (d ~/ sum);
      w.forEach((p, wi) {
        if (wi != 0) exact[p] = exact[p]! + unit * BigInt.from(wi);
      });
    }

    // Abrunden, dann den Rest (größter Rest, Gleichstand per Hash) verteilen
    final result = <String, int>{};
    final rest = <String, BigInt>{};
    var floorSum = 0;
    for (final p in ids) {
      final n = exact[p]!;
      var q = n ~/ d;
      if (n.isNegative && q * d != n) q -= BigInt.one;
      result[p] = q.toInt();
      rest[p] = n - q * d;
      floorSum += q.toInt();
    }
    var leftover = totalCents - floorSum;
    if (leftover > 0) {
      final order = ids.toList()
        ..sort((a, b) {
          final r = rest[b]!.compareTo(rest[a]!);
          if (r != 0) return r;
          final h = _fnv1a('$tieBreakSeed|$a').compareTo(_fnv1a('$tieBreakSeed|$b'));
          if (h != 0) return h;
          return a.compareTo(b);
        });
      for (final p in order) {
        if (leftover == 0) break;
        result[p] = result[p]! + 1;
        leftover--;
      }
    }

    final sorted = result.keys.toList()..sort();
    return {for (final k in sorted) k: result[k]!};
  }

  /// Anteile eines Einkaufs: Teilnehmer = [participants], sonst die Schlüssel
  /// der Gewichte, sonst der Zahler. Seed = Einkaufs-ID.
  static Map<String, int> sharesForPurchase(Purchase p, {List<String>? participants}) {
    final people = participants ??
        (p.weights != null && p.weights!.isNotEmpty
            ? (p.weights!.keys.toList()..sort())
            : [if (p.paidBy != null) p.paidBy!]);
    return computeShares(
      lines: p.lines,
      totalCents: p.totalCents,
      participants: people,
      weights: p.weights,
      tieBreakSeed: p.id,
    );
  }

  /// Saldo je Teilnehmer in Cent: + gezahlt − eigener Anteil; Ausgleich
  /// from → to: from +Betrag, to −Betrag. Positiv = bekommt Geld.
  /// Summe aller Salden ist 0.
  ///
  /// Übersprungen: gelöschte und persönliche Einkäufe, Einkäufe ohne Zahler,
  /// gelöschte Ausgleiche. Gespeicherte `shares` gelten, wenn ihre Summe zum
  /// Endpreis passt; sonst wird neu gerechnet.
  static Map<String, int> balances({
    required Iterable<Purchase> purchases,
    required Iterable<Settlement> settlements,
  }) {
    final bal = <String, int>{};
    void add(String id, int v) => bal[id] = (bal[id] ?? 0) + v;

    for (final p in purchases) {
      if (p.deleted || p.isPersonal || p.paidBy == null) continue;
      final stored = p.shares;
      final shares = stored != null && stored.isNotEmpty && stored.values.fold<int>(0, (a, b) => a + b) == p.totalCents
          ? stored
          : sharesForPurchase(p);
      if (shares.isEmpty) continue;
      add(p.paidBy!, p.totalCents);
      shares.forEach((id, c) => add(id, -c));
    }
    for (final s in settlements) {
      if (s.deleted) continue;
      add(s.fromParticipant, s.amountCents);
      add(s.toParticipant, -s.amountCents);
    }
    final keys = bal.keys.toList()..sort();
    return {for (final k in keys) k: bal[k]!};
  }

  /// Wer wem wie viel zahlt, damit alle Salden 0 werden. Gierig: der größte
  /// Schuldner zahlt dem größten Gläubiger; Gleichstand nach ID. Feste Reihenfolge.
  static List<Transfer> settleUp(Map<String, int> balances) {
    final debt = <String, int>{};
    final credit = <String, int>{};
    balances.forEach((id, v) {
      if (v < 0) debt[id] = -v;
      if (v > 0) credit[id] = v;
    });
    String biggest(Map<String, int> m) {
      String? best;
      for (final e in m.entries) {
        if (best == null || e.value > m[best]! || (e.value == m[best]! && e.key.compareTo(best) < 0)) best = e.key;
      }
      return best!;
    }

    final out = <Transfer>[];
    while (debt.isNotEmpty && credit.isNotEmpty) {
      final d = biggest(debt);
      final c = biggest(credit);
      final amount = debt[d]! < credit[c]! ? debt[d]! : credit[c]!;
      out.add(Transfer(d, c, amount));
      if ((debt[d] = debt[d]! - amount) == 0) debt.remove(d);
      if ((credit[c] = credit[c]! - amount) == 0) credit.remove(c);
    }
    return out;
  }

  static int _scaledWeight(num? w) {
    if (w == null || w.isNaN || w <= 0) return 0;
    return (w * 1000).round();
  }

  static BigInt _lcm(BigInt a, BigInt b) {
    if (b == BigInt.zero) return a;
    return a ~/ a.gcd(b) * b;
  }

  /// FNV-1a, 32 Bit, exakt auch im Web (wie offer_import_service).
  static int _fnv1a(String s) {
    var h = 0x811c9dc5;
    for (final b in utf8.encode(s)) {
      h ^= b;
      h = (h * 403 + ((h << 24) & 0xffffffff)) & 0xffffffff;
    }
    return h;
  }
}
