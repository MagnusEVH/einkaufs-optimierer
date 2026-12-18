// app/lib/core/services/open_price_service.dart
//
// Offene Preise: Preise aus Open Prices (Open Food Facts, ODbL), jede Nacht
// von der Funktion `offene-preise` in die Tabelle open_prices geholt (DE,
// 30 Tage). Die App ordnet sie dem Katalog zu, aber nur sichere Treffer:
// genau ein Katalogprodukt, dessen Namenswörter alle vorkommen (und keine
// fremden Wörter dazu), gleiche Bio-Eigenschaft, gleiche Packungsgröße (±5 %). Angebotspreise zählen nicht, es geht um den Regalpreis.
// Im Optimierer nach eigenem Bonpreis und Gemeinschaftspreis, vor dem Katalog.

import 'package:flutter/foundation.dart';
import '../models/product.dart';
import '../models/store.dart';
import 'catalog_service.dart';
import 'supabase_service.dart';

class OpenPriceRow {
  final String? name;
  final String? brand;
  final String? quantity;
  final String chain;
  final int priceCents;
  final bool discounted;
  final DateTime observedOn;
  const OpenPriceRow(
      {this.name,
      this.brand,
      this.quantity,
      required this.chain,
      required this.priceCents,
      this.discounted = false,
      required this.observedOn});

  static OpenPriceRow? fromJson(Map<String, dynamic> j) {
    final chain = j['chain'], price = j['price_cents'], day = j['observed_on'];
    if (chain is! String || price is! int || day is! String) return null;
    final d = DateTime.tryParse(day);
    if (d == null) return null;
    String? s(Object? v) =>
        v is String && v.trim().isNotEmpty ? v.trim() : null;
    return OpenPriceRow(
      name: s(j['product_name']),
      brand: s(j['brand']),
      quantity: s(j['quantity']),
      chain: chain,
      priceCents: price,
      discounted: j['discounted'] == true,
      observedOn: d,
    );
  }
}

class OpenPrice {
  final int medianCents;
  final int samples;
  final DateTime lastSeen;
  const OpenPrice(this.medianCents, this.samples, this.lastSeen);
}

/// "500 g" → (500, g), "1,5 l" → (1500, ml), "1 kg" → (1000, g); sonst null.
({double amount, String base})? parseQuantity(String? text) {
  if (text == null) return null;
  final m = RegExp(r'^\s*(\d+(?:[.,]\d+)?)\s*(kg|g|l|ml|cl)\s*$',
          caseSensitive: false)
      .firstMatch(text);
  if (m == null) return null;
  final n = double.parse(m.group(1)!.replaceAll(',', '.'));
  return switch (m.group(2)!.toLowerCase()) {
    'kg' => (amount: n * 1000, base: 'g'),
    'g' => (amount: n, base: 'g'),
    'l' => (amount: n * 1000, base: 'ml'),
    'cl' => (amount: n * 10, base: 'ml'),
    _ => (amount: n, base: 'ml'),
  };
}

/// Gleiche Packungsgröße wie das Katalogprodukt (±5 %)? Stück zählt nie.
bool sameSize(Product p, String? quantity) {
  final q = parseQuantity(quantity);
  final c = parseQuantity('${p.quantityAmount} ${p.quantityUnit}');
  if (q == null || c == null || q.base != c.base || c.amount <= 0) return false;
  return (q.amount - c.amount).abs() <= c.amount * 0.05;
}

// Wörter ohne Aussage über die Ware (zählen nicht als "fremd")
const _noise = {
  'fett',
  'kl',
  'klasse',
  'mit',
  'und',
  'der',
  'die',
  'das',
  'im',
  'in',
  'aus',
  'nº',
  'no',
  'nr',
  'frisch',
  'original'
};

/// Kernwörter: ohne Zahlen, Einheiten, Kurzwörter und Füllwörter.
Set<String> coreWords(String text) => CatalogService.tokenize(text)
    .where((t) =>
        t.length >= 3 &&
        !RegExp(r'\d').hasMatch(t) &&
        !_noise.contains(t) &&
        !const {'ml', 'kg', 'cl'}.contains(t))
    .toSet();

/// Alle Kernwörter des Katalognamens im Text, und keine fremden dazu.
bool sameWords(Product p, String name) {
  final want = coreWords(p.name);
  final have = coreWords(name);
  return want.isNotEmpty &&
      want.length == have.length &&
      want.every(have.contains);
}

/// Sicheres Katalogprodukt für eine Zeile, sonst null.
Product? sureMatch(OpenPriceRow r) {
  final name = r.name;
  if (name == null) return null;
  final match = CatalogService.matchCandidates(name);
  if (match.level == MatchLevel.none || match.level == MatchLevel.compound) {
    return null;
  }
  final bio = CatalogService.tokenize(name).contains('bio');
  final fits = match.candidates
      .where((p) => CatalogService.tokenize(p.name).contains('bio') == bio)
      .where((p) => sameSize(p, r.quantity))
      .where((p) => sameWords(p, name))
      .toList();
  return fits.length == 1 ? fits.single : null;
}

int _median(List<int> v) {
  final s = [...v]..sort();
  final mid = s.length ~/ 2;
  return s.length.isOdd ? s[mid] : ((s[mid - 1] + s[mid]) / 2).round();
}

/// Median je Produkt und Kette aus sicheren, regulären Preisen der letzten 30 Tage.
Map<String, OpenPrice> aggregateOpenPrices(
    List<OpenPriceRow> rows, DateTime now) {
  final byKey = <String, List<OpenPriceRow>>{};
  final cutoff =
      DateTime(now.year, now.month, now.day).subtract(const Duration(days: 30));
  for (final r in rows) {
    if (r.discounted || r.observedOn.isBefore(cutoff)) continue;
    final p = sureMatch(r);
    if (p == null) continue;
    byKey.putIfAbsent('${p.id}|${r.chain}', () => []).add(r);
  }
  return {
    for (final e in byKey.entries)
      e.key: OpenPrice(
        _median([for (final r in e.value) r.priceCents]),
        e.value.length,
        e.value.map((r) => r.observedOn).reduce((a, b) => a.isAfter(b) ? a : b),
      ),
  };
}

class OpenPriceService {
  static Map<String, OpenPrice> _byKey = {};

  static OpenPrice? of(String productId, SupermarketChain chain) =>
      _byKey['$productId|${chain.name}'];

  @visibleForTesting
  static void setForTest(Map<String, OpenPrice> data) => _byKey = data;

  /// Nach dem Katalog laden (braucht ihn für die Zuordnung). Nur angemeldet.
  static Future<void> load({DateTime? now}) async {
    final c = SupabaseService.client;
    if (c == null || SupabaseService.isDemoMode || !SupabaseService.isSignedIn) {
      return;
    }
    try {
      final rows = await c
          .from('open_prices')
          .select(
              'product_name, brand, quantity, chain, price_cents, discounted, observed_on')
          .limit(5000);
      _byKey = aggregateOpenPrices([
        for (final r in rows)
          if (OpenPriceRow.fromJson(r) case final x?) x
      ], now ?? DateTime.now());
      debugPrint('Offene Preise: ${_byKey.length} sichere Zuordnungen');
    } catch (e) {
      debugPrint('Offene Preise nicht geladen: $e');
    }
  }
}
