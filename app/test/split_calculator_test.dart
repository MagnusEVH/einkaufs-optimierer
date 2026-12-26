// Kosten teilen, Schritt B: Aufteilung je Bon, Salden, Ausgleich, Modell-JSON.

import 'dart:math';

import 'package:einkaufs_optimierer/core/models/purchase.dart';
import 'package:einkaufs_optimierer/core/models/settlement.dart';
import 'package:einkaufs_optimierer/core/services/split_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

const _abc = ['a', 'b', 'c'];

PurchaseLine _l(int cents, {String kind = LineKind.artikel, Set<String> to = const {}, String title = 'X'}) =>
    PurchaseLine(title: title, lineCents: cents, kind: kind, forParticipants: to);

Map<String, int> _split(List<PurchaseLine> lines,
        {int? total, List<String> people = _abc, Map<String, num>? weights, String seed = 'bon-1'}) =>
    SplitCalculator.computeShares(
      lines: lines,
      totalCents: total ?? lines.fold<int>(0, (a, l) => a + l.lineCents),
      participants: people,
      weights: weights,
      tieBreakSeed: seed,
    );

int _sum(Map<String, int> m) => m.values.fold(0, (a, b) => a + b);

Purchase _p(String id, String paidBy, int total, List<PurchaseLine> lines,
        {String? household = 'g1', Map<String, num>? weights, bool deleted = false}) =>
    Purchase(
      id: id,
      householdId: household,
      paidBy: paidBy,
      boughtOn: DateTime(2026, 12, 20),
      chain: 'rewe',
      totalCents: total,
      weights: weights ?? {for (final x in _abc) x: 1},
      lines: lines,
      updatedAt: DateTime(2026, 12, 20),
      deleted: deleted,
    );

void main() {
  group('computeShares', () {
    test('gleich auf 3 mit Restcent: stabil und unabhängig von der Reihenfolge', () {
      final r1 = _split([_l(100)]);
      final r2 = _split([_l(100)], people: ['c', 'a', 'b']);
      final r3 = _split([_l(100)]);
      expect(_sum(r1), 100);
      expect(r1.values.toList()..sort(), [33, 33, 34]);
      expect(r2, r1);
      expect(r3, r1);
      expect(r1.keys, containsAll(_abc));
    });

    test('Artikel für eine Person', () {
      expect(_split([_l(300, to: {'a'}), _l(600)]), {'a': 500, 'b': 200, 'c': 200});
    });

    test('Artikel für 2 von 3', () {
      final r = _split([_l(301, to: {'a', 'b'}), _l(300)]);
      expect(r['c'], 100);
      expect([r['a'], r['b']]..sort(), [250, 251]);
      expect(_sum(r), 601);
    });

    test('Pfand folgt seinem Artikel', () {
      final r = _split([
        _l(99, to: {'a'}, title: 'WASSER'),
        _l(25, kind: LineKind.pfand),
        _l(300, title: 'BROT'),
      ]);
      expect(r, {'a': 224, 'b': 100, 'c': 100});
    });

    test('Pfand ohne Artikel darüber: alle', () {
      expect(_split([_l(30, kind: LineKind.pfand), _l(300, to: {'a'})]), {'a': 310, 'b': 10, 'c': 10});
    });

    test('Rabatt folgt seinem Artikel (negativ)', () {
      final r = _split([
        _l(500, to: {'b'}, title: 'KAESE'),
        _l(-100, kind: LineKind.rabatt),
        _l(300, title: 'MILCH'),
      ]);
      expect(r, {'a': 100, 'b': 500, 'c': 100});
    });

    test('ausdrückliches for beim Pfand gilt', () {
      expect(_split([_l(100, to: {'a'}), _l(30, kind: LineKind.pfand, to: {'b'})]), {'a': 100, 'b': 30, 'c': 0});
    });

    test('Differenz tragen alle, auch als Rest zum Endpreis', () {
      final withLine = _split([_l(600, to: {'a'}), _l(30, kind: LineKind.differenz)]);
      expect(withLine, {'a': 610, 'b': 10, 'c': 10});
      expect(_split([_l(600, to: {'a'})], total: 630), withLine);
      // Nicht lesbar ebenso
      expect(_split([_l(600, to: {'a'}), _l(30, kind: LineKind.unbekannt)]), withLine);
    });

    test('Gewichte 2:1', () {
      expect(_split([_l(300)], people: ['a', 'b'], weights: {'a': 2, 'b': 1}), {'a': 200, 'b': 100});
      // Gewicht 0 ohne eigene Zeile = 0
      expect(_split([_l(300)], weights: {'a': 2, 'b': 1, 'c': 0}), {'a': 200, 'b': 100, 'c': 0});
      // Alles 0 = gleich
      expect(_split([_l(300)], weights: {'a': 0, 'b': 0, 'c': 0}), {'a': 100, 'b': 100, 'c': 100});
    });

    test('alles für eine Person', () {
      expect(
        _split([_l(100, to: {'a'}), _l(200, to: {'a'}), _l(25, kind: LineKind.pfand)]),
        {'a': 325, 'b': 0, 'c': 0},
      );
    });

    test('ausgetretenes Mitglied in for ist nur eine ID', () {
      final r = _split([_l(100, to: {'x'}), _l(200)], people: ['a', 'b']);
      expect(r, {'a': 100, 'b': 100, 'x': 100});
    });

    test('niemand da: leer', () {
      expect(_split([_l(100)], people: const []), isEmpty);
    });

    test('Zufall (200 Fälle): Summe exakt, Anteil höchstens 1 Cent über dem Exakten, Reihenfolge egal', () {
      final rnd = Random(42);
      const kinds = [LineKind.artikel, LineKind.artikel, LineKind.artikel, LineKind.pfand, LineKind.leergut, LineKind.rabatt, LineKind.differenz, LineKind.unbekannt];
      for (var n = 0; n < 200; n++) {
        final people = [for (var i = 0; i < 1 + rnd.nextInt(6); i++) 'p$i'];
        final pool = [...people, 'ex1', 'ex2'];
        final lines = <PurchaseLine>[];
        for (var i = 0; i < rnd.nextInt(15); i++) {
          final kind = kinds[rnd.nextInt(kinds.length)];
          final neg = kind == LineKind.rabatt || kind == LineKind.leergut;
          final cents = neg ? -(1 + rnd.nextInt(200)) : 1 + rnd.nextInt(3000);
          final to = rnd.nextInt(3) == 0 ? (pool.toList()..shuffle(rnd)).take(1 + rnd.nextInt(3)).toSet() : <String>{};
          lines.add(_l(cents, kind: kind, to: to));
        }
        final weights = rnd.nextBool() ? null : {for (final p in people) p: rnd.nextInt(4)};
        final total = lines.fold<int>(0, (a, l) => a + l.lineCents) + rnd.nextInt(50) - 10;
        final r = _split(lines, total: total, people: people, weights: weights, seed: 'case$n');
        expect(_sum(r), total, reason: 'Fall $n');
        expect(_split(lines, total: total, people: people.reversed.toList(), weights: weights, seed: 'case$n'), r);

        // Exakt (double) unabhängig nachrechnen
        final eff = SplitCalculator.effectiveFor(lines);
        var w = {for (final p in people) p: weights == null ? 1.0 : weights[p]!.toDouble()};
        if (w.values.every((x) => x == 0)) w = {for (final p in people) p: 1.0};
        final ws = w.values.fold<double>(0, (a, b) => a + b);
        final exact = <String, double>{};
        void shareAll(int c) => w.forEach((p, x) => exact[p] = (exact[p] ?? 0) + c * x / ws);
        for (var i = 0; i < lines.length; i++) {
          if (eff[i].isEmpty) {
            shareAll(lines[i].lineCents);
          } else {
            for (final p in eff[i]) {
              exact[p] = (exact[p] ?? 0) + lines[i].lineCents / eff[i].length;
            }
          }
        }
        shareAll(total - lines.fold<int>(0, (a, l) => a + l.lineCents));
        exact.forEach((p, e) {
          expect(r[p]! >= (e - 1e-6).floor(), isTrue, reason: 'Fall $n, $p: ${r[p]} < $e');
          expect(r[p]! <= (e + 1e-6).floor() + 1, isTrue, reason: 'Fall $n, $p: ${r[p]} > $e');
        });
      }
    });
  });

  group('balances und settleUp', () {
    test('3 Personen mit Ausgleich', () {
      final purchases = [
        _p('p1', 'a', 900, [_l(900)]),
        _p('p2', 'b', 300, [_l(300, to: {'c'})]),
        _p('p3', 'c', 150, [_l(150, to: {'a', 'b'})]),
        _p('p4', 'b', 999, [_l(999)], deleted: true),
        _p('p5', 'b', 999, [_l(999)], household: null),
      ];
      final settlements = [
        Settlement(id: 's1', householdId: 'g1', fromParticipant: 'c', toParticipant: 'a', amountCents: 100, settledOn: DateTime(2026, 12, 21)),
        Settlement(id: 's2', householdId: 'g1', fromParticipant: 'b', toParticipant: 'a', amountCents: 5000, settledOn: DateTime(2026, 12, 21), deleted: true),
      ];
      final bal = SplitCalculator.balances(purchases: purchases, settlements: settlements);
      expect(bal, {'a': 425, 'b': -75, 'c': -350});
      expect(_sum(bal), 0);
      final t = SplitCalculator.settleUp(bal);
      expect(t, const [Transfer('c', 'a', 350), Transfer('b', 'a', 75)]);
    });

    test('gespeicherte shares gelten, wenn sie zum Endpreis passen', () {
      final p = _p('p1', 'a', 300, [_l(300)]);
      final withShares = p.copyWith(shares: {'a': 0, 'b': 300, 'c': 0});
      expect(SplitCalculator.balances(purchases: [withShares], settlements: const []), {'a': 300, 'b': -300, 'c': 0});
    });

    test('Zufall: Salden summieren sich zu 0, Ausgleich gleicht alles aus', () {
      final rnd = Random(7);
      for (var n = 0; n < 50; n++) {
        final purchases = [
          for (var i = 0; i < 1 + rnd.nextInt(6); i++)
            _p('p$n-$i', _abc[rnd.nextInt(3)], 0, const []).copyWith(
              lines: [_l(1 + rnd.nextInt(5000)), _l(1 + rnd.nextInt(500), to: {_abc[rnd.nextInt(3)]})],
            ),
        ].map((p) => p.copyWith(totalCents: p.linesSum)).toList();
        final bal = SplitCalculator.balances(purchases: purchases, settlements: const []);
        expect(_sum(bal), 0);
        final after = Map<String, int>.from(bal);
        for (final t in SplitCalculator.settleUp(bal)) {
          expect(t.amountCents, greaterThan(0));
          after[t.from] = after[t.from]! + t.amountCents;
          after[t.to] = after[t.to]! - t.amountCents;
        }
        expect(after.values.every((v) => v == 0), isTrue);
      }
    });
  });

  group('Modell', () {
    test('for: String für eine Person, Liste für mehrere, fehlt für alle', () {
      const one = PurchaseLine(title: 'A', lineCents: 1, forParticipants: {'a'});
      const two = PurchaseLine(title: 'A', lineCents: 1, forParticipants: {'b', 'a'});
      const none = PurchaseLine(title: 'A', lineCents: 1);
      expect(one.toJson()['for'], 'a');
      expect(two.toJson()['for'], ['a', 'b']);
      expect(none.toJson().containsKey('for'), isFalse);
      expect(PurchaseLine.fromJson(one.toJson()).forParticipants, {'a'});
      expect(PurchaseLine.fromJson(two.toJson()).forParticipants, {'a', 'b'});
      expect(PurchaseLine.fromJson(none.toJson()).forParticipants, isEmpty);
      expect(PurchaseLine.fromJson(const {'title': 'A', 'line_cents': 1, 'for': ['a', 'a', 'b']}).forParticipants, {'a', 'b'});
      expect(one.forParticipant, 'a');
      expect(two.forParticipant, isNull);
    });

    test('Einheit, Preis je Einheit und Händler überleben JSON', () {
      final p = Purchase(
        id: 'x',
        boughtOn: DateTime(2026, 12, 24),
        chain: 'other',
        merchant: 'Aral',
        totalCents: 8153,
        lines: const [
          PurchaseLine(title: 'SUPER E10', lineCents: 8153, quantity: 45.32, unit: LineUnit.l, unitPriceMills: 1799),
        ],
        updatedAt: DateTime(2026, 12, 24),
      );
      final j = p.toJson();
      expect(p.toServer()['merchant'], 'Aral');
      final back = Purchase.fromJson(j);
      expect(back.merchant, 'Aral');
      expect(back.lines.single.unit, 'l');
      expect(back.lines.single.unitPriceMills, 1799);
      expect(back.lines.single.quantity, 45.32);
    });

    test('copyWith kann householdId und paidBy leeren und Teilen setzen', () {
      final p = _p('p1', 'a', 300, [_l(300)]);
      final q = p.copyWith(householdId: null, paidBy: null, weights: null, shares: {'a': 300}, splitVersion: 2, merchant: 'Hofladen');
      expect(q.householdId, isNull);
      expect(q.paidBy, isNull);
      expect(q.weights, isNull);
      expect(q.shares, {'a': 300});
      expect(q.splitVersion, 2);
      expect(q.merchant, 'Hofladen');
      final r = q.copyWith(note: 'x');
      expect(r.merchant, 'Hofladen');
      expect(r.shares, {'a': 300});
    });

    test('amountLabel', () {
      expect(const PurchaseLine(title: 'E10', lineCents: 8153, quantity: 45.32, unit: 'l', unitPriceMills: 1799).amountLabel,
          '45,32 l × 1,799 €/l');
      expect(const PurchaseLine(title: 'Äpfel', lineCents: 135, quantity: 0.452, unit: 'kg', unitPriceMills: 2990).amountLabel,
          '0,452 kg × 2,99 €/kg');
      expect(const PurchaseLine(title: 'Milch', lineCents: 198, quantity: 2).amountLabel, '2 × 0,99 €');
      expect(const PurchaseLine(title: 'Milch', lineCents: 99).amountLabel, isNull);
      expect(const PurchaseLine(title: 'Käse', lineCents: 300, quantity: 0.2, unit: 'kg').amountLabel, '0,2 kg');
    });

    test('Settlement JSON', () {
      final s = Settlement(
        id: 's1',
        householdId: 'g1',
        fromParticipant: 'a',
        toParticipant: 'b',
        amountCents: 1234,
        settledOn: DateTime(2026, 12, 24),
        note: 'bar',
      );
      expect(s.toServer(), {
        'id': 's1',
        'household_id': 'g1',
        'from_participant': 'a',
        'to_participant': 'b',
        'amount_cents': 1234,
        'settled_on': '2026-12-24',
        'note': 'bar',
      });
      final back = Settlement.fromJson(s.toJson());
      expect(back.amountCents, 1234);
      expect(back.settledOn, DateTime(2026, 12, 24));
      expect(back.sync, s.sync);
    });
  });
}
