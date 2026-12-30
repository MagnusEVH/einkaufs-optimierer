// Geprüfte Strichcodes (ean_match.dart): gültig, im Katalog vorhanden, nur bei
// passender Größe, und bis zum Preis im Optimierer verdrahtet.

import 'package:einkaufs_optimierer/core/services/catalog_service.dart';
import 'package:einkaufs_optimierer/core/services/ean_match.dart';
import 'package:einkaufs_optimierer/core/services/open_price_service.dart';
import 'package:einkaufs_optimierer/core/services/price_match.dart';
import 'package:flutter_test/flutter_test.dart';

/// Prüfziffer nach GS1 (EAN-8 und EAN-13).
bool validEan(String code) {
  if (!RegExp(r'^(\d{8}|\d{13})$').hasMatch(code)) return false;
  final digits = code.split('').map(int.parse).toList();
  final check = digits.removeLast();
  var sum = 0;
  for (var i = 0; i < digits.length; i++) {
    sum += digits[digits.length - 1 - i] * (i.isEven ? 3 : 1);
  }
  return (10 - sum % 10) % 10 == check;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => CatalogService.loadCatalog());

  test('jeder Strichcode ist gültig und gehört zu genau einem Katalogprodukt', () {
    eanToCatalogName.forEach((ean, name) {
      expect(validEan(ean), isTrue, reason: ean);
      expect(CatalogService.products.where((p) => p.name == name), hasLength(1), reason: '$ean → $name');
      expect(ean, isNot(startsWith('5712')), reason: 'dänische Kette Netto');
    });
  });

  test('Strichcode hilft bei Tippfehlern und Stückware ohne Größe', () {
    expect(matchProduct(name: 'Nutelle', brand: 'Ferrero', quantity: '450 g'), isNull, reason: 'nur über den Namen nicht sicher');
    expect(matchProduct(ean: '4008400401621', name: 'Nutelle', brand: 'Ferrero', quantity: '450 g')?.name,
        'Nutella Nuss-Nougat-Creme 450g');
    expect(matchProduct(ean: '4316268558259', name: 'Eisbergsalat')?.name, 'Eisbergsalat');
    expect(matchProduct(ean: '4008400401621')?.name, 'Nutella Nuss-Nougat-Creme 450g', reason: 'Name fehlt');
  });

  test('andere Packungsgröße: Strichcode zählt nicht', () {
    expect(matchProduct(ean: '4008400401621', name: 'Nutella', brand: 'Nutella', quantity: '400 g'), isNull);
  });

  test('unbekannter Strichcode: weiter nur über den Namen', () {
    expect(matchProduct(ean: '4000000000006', name: 'Skyr Natur', brand: 'Milbona', quantity: '500 g')?.name, 'Skyr Natur 500g');
    expect(matchProduct(ean: '4000000000006', name: 'Nutelle', brand: 'Ferrero', quantity: '450 g'), isNull);
  });

  test('Tagesdaten und Tabelle reichen den Strichcode bis zum Preis durch', () {
    final now = DateTime(2026, 12, 30);
    final nutella = CatalogService.products.firstWhere((p) => p.name == 'Nutella Nuss-Nougat-Creme 450g');
    final rows = rowsFromSnapshot({
      'chains': ['rewe'],
      'p': [
        ['4008400401621', 'Nutelle', 'Ferrero', '450 g', [[0, 399, 2, '2026-12-20']]],
        // gleicher Text, anderer Strichcode: darf das Ergebnis nicht erben
        ['4000000000006', 'Nutelle', 'Ferrero', '450 g', [[0, 99, 1, '2026-12-20']]],
      ],
    });
    final prices = aggregateOpenPrices(rows, now);
    expect(prices.keys, ['${nutella.id}|rewe']);
    expect(prices.values.single.medianCents, 399);

    final fromTable = OpenPriceRow.fromJson({
      'product_code': '4008400401621', 'product_name': 'Nutelle', 'brand': 'Ferrero', 'quantity': '450 g', //
      'chain': 'rewe', 'price_cents': 399, 'observed_on': '2026-12-20',
    });
    expect(sureMatch(fromTable!)?.id, nutella.id);
  });
}
