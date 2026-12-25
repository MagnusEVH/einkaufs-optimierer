// app/lib/core/services/expense_stats.dart
//
// Auswertungen fürs Ausgabenbuch: Monat, Vormonat, Wochen, Markt, Warengruppe.
// Reine Funktionen auf einer Liste von Einkäufen (Cent-Beträge).

import '../models/purchase.dart';
import '../models/store.dart';
import 'item_icons.dart';

class Month {
  final int year;
  final int month;
  const Month(this.year, this.month);

  factory Month.of(DateTime d) => Month(d.year, d.month);

  Month get previous => month == 1 ? Month(year - 1, 12) : Month(year, month - 1);
  Month get next => month == 12 ? Month(year + 1, 1) : Month(year, month + 1);

  bool contains(DateTime d) => d.year == year && d.month == month;
  int get days => DateTime(year, month + 1, 0).day;

  static const _names = [
    'Januar', 'Februar', 'März', 'April', 'Mai', 'Juni',
    'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember',
  ];
  String get name => _names[month - 1];
  String get label => '$name $year';

  @override
  bool operator ==(Object other) => other is Month && other.year == year && other.month == month;
  @override
  int get hashCode => year * 12 + month;
}

/// Ein Balken: Bezeichnung, Betrag, optional Symbol.
class Share {
  final String label;
  final int cents;
  final String? icon;
  const Share(this.label, this.cents, [this.icon]);
}

class ExpenseStats {
  ExpenseStats._();

  static List<Purchase> inMonth(Iterable<Purchase> all, Month m) =>
      all.where((p) => !p.deleted && m.contains(p.boughtOn)).toList();

  static int total(Iterable<Purchase> ps) => ps.fold(0, (a, p) => a + p.totalCents);

  static String chainName(String chain) {
    for (final c in SupermarketChain.values) {
      if (c.name == chain) return c.displayName;
    }
    return 'Anderer Laden';
  }

  /// Name des Ladens: Händlername vom Bon (Tankstelle, unbekannter Laden),
  /// sonst die Kette.
  static String shopName(Purchase p) {
    final m = p.merchant?.trim();
    return m != null && m.isNotEmpty ? m : chainName(p.chain);
  }

  /// Je Markt, größter zuerst.
  static List<Share> byChain(Iterable<Purchase> ps) {
    final m = <String, int>{};
    for (final p in ps) {
      final name = shopName(p);
      m[name] = (m[name] ?? 0) + p.totalCents;
    }
    return _sorted(m.entries.map((e) => Share(e.key, e.value)));
  }

  /// Warengruppe „Tanken“ (Kraftstoff vom Tankbeleg, Kategorie 'tanken').
  static const fuelId = 'tanken';
  static const fuelLabel = 'Tanken';
  static const fuelIcon = '⛽';

  static const otherLabel = 'Pfand & Sonstiges';

  /// Je Warengruppe aus den Positionen. Pfand, Leergut, Rabatt ohne Artikel,
  /// Differenz und Unlesbares landen in „Pfand & Sonstiges“. Summe = Monatssumme.
  static List<Share> byCategory(Iterable<Purchase> ps) {
    final cents = <String, int>{};
    final icons = <String, String>{};
    for (final p in ps) {
      for (final l in p.lines) {
        if (l.category == fuelId) {
          cents[fuelLabel] = (cents[fuelLabel] ?? 0) + l.lineCents;
          icons[fuelLabel] = fuelIcon;
          continue;
        }
        final cat = l.kind == LineKind.artikel && l.category != null ? ItemIcons.byId(l.category!) : null;
        final label = cat == null || cat.id == ItemIcons.other.id ? otherLabel : cat.name;
        cents[label] = (cents[label] ?? 0) + l.lineCents;
        icons[label] = cat == null || cat.id == ItemIcons.other.id ? ItemIcons.other.icon : cat.icon;
      }
    }
    return _sorted(cents.entries.map((e) => Share(e.key, e.value, icons[e.key])));
  }

  /// Je Woche des Monats (1.–7., 8.–14., …), in Reihenfolge.
  static List<Share> byWeek(Iterable<Purchase> ps, Month m) {
    final out = <Share>[];
    for (var start = 1; start <= m.days; start += 7) {
      final end = (start + 6).clamp(1, m.days);
      final sum = ps.where((p) => p.boughtOn.day >= start && p.boughtOn.day <= end).fold(0, (a, p) => a + p.totalCents);
      out.add(Share('$start.–$end.', sum));
    }
    return out;
  }

  static List<Share> _sorted(Iterable<Share> s) => s.where((x) => x.cents != 0).toList()..sort((a, b) => b.cents.compareTo(a.cents));
}
