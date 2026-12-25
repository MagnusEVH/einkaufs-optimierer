// Ausgabenbuch Schritt A: Bon-Übergabe Version 2, Bon → Einkauf, Puffer.

import 'dart:convert';

import 'package:einkaufs_optimierer/core/models/purchase.dart';
import 'package:einkaufs_optimierer/core/models/store.dart';
import 'package:einkaufs_optimierer/core/services/catalog_service.dart';
import 'package:einkaufs_optimierer/core/services/expense_service.dart';
import 'package:einkaufs_optimierer/core/services/expense_stats.dart';
import 'package:einkaufs_optimierer/core/services/item_icons.dart';
import 'package:einkaufs_optimierer/core/services/observed_price_service.dart';
import 'package:einkaufs_optimierer/core/services/offer_import_service.dart';
import 'package:einkaufs_optimierer/core/services/preferences_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _encode(Map<String, dynamic> p) => base64Url.encode(utf8.encode(json.encode(p))).replaceAll('=', '');

/// Wie bon.html sendet. [receipt] = Version-2-Teil (null = alte Bon-Seite).
Map<String, dynamic> _bon({String chain = 'rewe', Map<String, dynamic>? receipt, List<Map<String, dynamic>>? offers}) => {
      'v': 1,
      'kind': 'receipt',
      'chain': chain,
      'source_url': 'kassenbon',
      'captured_at': '2026-12-02T18:00:00.000Z',
      'valid_from': '2026-12-02',
      'valid_to': '2026-12-02',
      'valid_guessed': false,
      'loyalty': {'detected': false},
      'offers': offers ??
          [
            {'title': 'JA! H-MILCH 1,5%', 'price_cents': 99},
            {'title': 'BANANE CHIQUITA', 'price_cents': 299},
          ],
      if (receipt != null) 'receipt': receipt,
    };

Map<String, dynamic> _v2({int? total = 412}) => {
      'v': 2,
      'total_cents': total,
      'lines': [
        {'title': 'JA! H-MILCH 1,5%', 'line_cents': 198, 'quantity': 2, 'kind': 'artikel'},
        {'title': 'BANANE CHIQUITA', 'line_cents': 135, 'quantity': 1, 'kind': 'artikel'},
        {'title': 'PFAND 0,25 EURO', 'line_cents': 25, 'quantity': 1, 'kind': 'pfand'},
        {'title': 'LEERGUT', 'line_cents': -25, 'quantity': 1, 'kind': 'leergut'},
      ],
    };

Uri _uri(Map<String, dynamic> p) => Uri.parse('https://example.org/app/#import=${_encode(p)}');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await CatalogService.loadCatalog();
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PreferencesStorage.simulateReload();
  });

  group('G2 Übergabe Version 2', () {
    test('Version 1 (alte Bon-Seite) wird wie bisher gelesen, ohne Bonteil', () {
      final b = OfferImportService.fromUri(_uri(_bon()))!;
      expect(b.isReceipt, isTrue);
      expect(b.candidates.length, 2);
      expect(b.receiptLines, isNull);
      expect(b.receiptTotalCents, isNull);
    });

    test('Version 2: Endpreis und alle Zeilen kommen an', () {
      final b = OfferImportService.fromUri(_uri(_bon(receipt: _v2())))!;
      expect(b.receiptTotalCents, 412);
      expect(b.receiptLines!.map((l) => l['kind']), ['artikel', 'artikel', 'pfand', 'leergut']);
    });

    test('Bon einer Kette ohne Preise (EDEKA) wird angenommen, lernt aber keine Preise', () async {
      final b = OfferImportService.fromUri(_uri(_bon(chain: 'edeka', receipt: _v2())))!;
      expect(b.chain, SupermarketChain.edeka);
      expect(b.learnsPrices, isFalse);
      await ObservedPriceService.load();
      final before = ObservedPriceService.all.length;
      expect(await OfferImportService.saveReceipt(b), 0);
      expect(ObservedPriceService.all.length, before, reason: 'keine Bonpreise für EDEKA');
    });

    test('Angebote (kein Bon) von EDEKA bleiben abgelehnt', () {
      final offers = _bon(chain: 'edeka')..['kind'] = 'offers';
      expect(OfferImportService.fromUri(_uri(offers)), isNull);
    });
  });

  group('G3 Bon → Einkauf', () {
    test('Endpreis = Bonsumme, Positionen mit Menge und Warengruppe, Pfand/Leergut eigene Art', () {
      final p = PurchaseBuilder.fromReceipt(OfferImportService.fromUri(_uri(_bon(receipt: _v2(total: 333))))!);
      expect(p.totalCents, 333);
      expect(p.linesSum, p.totalCents);
      expect(p.lines.map((l) => l.kind), ['artikel', 'artikel', 'pfand', 'leergut']);
      expect(p.lines.first.quantity, 2);
      expect(p.lines.first.lineCents, 198);
      expect(ItemIcons.byId(p.lines.first.category!).name, 'Molkerei & Eier');
      expect(p.lines.where((l) => l.kind == LineKind.pfand).single.category, isNull);
      expect(p.isPersonal, isTrue);
      expect(p.boughtOn, DateTime(2026, 12, 2));
    });

    test('Weicht die Summe ab, gleicht eine Zeile „Differenz“ aus (Endpreis zählt)', () {
      final p = PurchaseBuilder.fromReceipt(OfferImportService.fromUri(_uri(_bon(receipt: _v2(total: 412))))!);
      expect(p.totalCents, 412);
      final diff = p.lines.where((l) => l.kind == LineKind.differenz).single;
      expect(diff.lineCents, 412 - 333);
      expect(p.linesSum, 412);
    });

    test('Ohne Bonsumme: Endpreis = Summe der Positionen, keine Differenz', () {
      final p = PurchaseBuilder.fromReceipt(OfferImportService.fromUri(_uri(_bon(receipt: _v2(total: null))))!);
      expect(p.totalCents, 333);
      expect(p.lines.any((l) => l.kind == LineKind.differenz), isFalse);
    });

    test('Alte Bon-Seite: Stückpreise als Positionen, Summe stimmt', () {
      final p = PurchaseBuilder.fromReceipt(OfferImportService.fromUri(_uri(_bon()))!);
      expect(p.totalCents, 99 + 299);
      expect(p.linesSum, p.totalCents);
    });

    test('Tankbeleg: Händler, Liter, Preis je Liter und Kategorie Tanken kommen an', () {
      final batch = OfferImportService.fromUri(_uri(_bon(chain: 'other', offers: const [], receipt: {
        'v': 2,
        'total_cents': 8453,
        'merchant': 'Aral',
        'lines': [
          {'title': 'Super E10', 'line_cents': 8153, 'quantity': 45.32, 'unit': 'l', 'unit_price_mills': 1799, 'category': 'tanken', 'kind': 'artikel'},
          {'title': 'Kaffee groß', 'line_cents': 300, 'quantity': 1, 'kind': 'artikel'},
        ],
      })))!;
      final p = PurchaseBuilder.fromReceipt(batch);
      expect(p.merchant, 'Aral');
      expect(p.chain, 'other');
      final fuel = p.lines.first;
      expect(fuel.quantity, 45.32);
      expect(fuel.unit, 'l');
      expect(fuel.unitPriceMills, 1799);
      expect(fuel.category, 'tanken');
      expect(p.lines[1].category, isNot('tanken'));
      expect(ExpenseStats.byCategory([p]).first.label, 'Tanken');
    });

    test('Derselbe Bon ergibt dieselbe ID (zweimal übernehmen verdoppelt nichts), ein anderer nicht', () {
      final a = PurchaseBuilder.fromReceipt(OfferImportService.fromUri(_uri(_bon(receipt: _v2())))!);
      final b = PurchaseBuilder.fromReceipt(OfferImportService.fromUri(_uri(_bon(receipt: _v2())))!);
      final c = PurchaseBuilder.fromReceipt(OfferImportService.fromUri(_uri(_bon(receipt: _v2(total: 999))))!);
      expect(a.id, b.id);
      expect(a.id, isNot(c.id));
      expect(RegExp(r'^[0-9a-f-]{36}$').hasMatch(a.id), isTrue, reason: 'UUID für den Server');
      final batch = OfferImportService.fromUri(_uri(_bon(receipt: _v2())))!;
      expect(PurchaseBuilder.fromReceipt(batch, owner: 'konto-a').id, isNot(PurchaseBuilder.fromReceipt(batch, owner: 'konto-b').id),
          reason: 'zwei Konten, derselbe Bon: verschiedene Zeilen auf dem Server');
    });

    test('Serverform: nur erlaubte Felder, Positionen mit Art', () {
      final p = PurchaseBuilder.fromReceipt(OfferImportService.fromUri(_uri(_bon(receipt: _v2())))!);
      final s = p.toServer();
      expect(s.keys.toSet().difference({'id', 'bought_on', 'chain', 'total_cents', 'source', 'items'}), isEmpty);
      expect(s['bought_on'], '2026-12-02');
      expect((s['items'] as List).every((i) => LineKind.all.contains(i['kind'])), isTrue);
      final back = Purchase.fromJson(p.toJson());
      expect(back.totalCents, p.totalCents);
      expect(back.lines.length, p.lines.length);
    });
  });

  group('G8 Puffer', () {
    test('Bon aus der Adresse überlebt Neuladen und kommt ohne Adresse wieder', () async {
      expect(OfferImportService.fromUri(_uri(_bon(receipt: _v2()))), isNotNull);
      await Future<void>.delayed(Duration.zero);
      PreferencesStorage.simulateReload();
      final again = await OfferImportService.fromUriOrBuffer(Uri.parse('https://example.org/app/'));
      expect(again, isNotNull);
      expect(again!.receiptTotalCents, 412);
    });

    test('Nach Übernehmen oder Verwerfen ist der Puffer leer', () async {
      OfferImportService.fromUri(_uri(_bon(receipt: _v2())));
      await OfferImportService.clearBuffered();
      expect(await OfferImportService.fromUriOrBuffer(Uri.parse('https://example.org/app/')), isNull);
    });

    test('Ungültige Daten werden nicht gepuffert', () async {
      expect(OfferImportService.fromUri(Uri.parse('https://example.org/app/#import=kaputt')), isNull);
      expect(await OfferImportService.fromUriOrBuffer(Uri.parse('https://example.org/app/')), isNull);
    });
  });
}
