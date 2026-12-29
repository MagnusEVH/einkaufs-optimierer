// Angebote mit anderer Menge ("je 100 g", "12 x 1 l") sind kein Packungspreis.

import 'dart:convert';

import 'package:einkaufs_optimierer/core/models/store.dart';
import 'package:einkaufs_optimierer/core/services/catalog_service.dart';
import 'package:einkaufs_optimierer/core/services/offer_import_service.dart';
import 'package:einkaufs_optimierer/core/services/offer_products.dart';
import 'package:einkaufs_optimierer/core/services/optimizer_service.dart';
import 'package:einkaufs_optimierer/core/services/preferences_storage.dart';
import 'package:einkaufs_optimierer/core/services/wallet_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

ImportBatch _batch(List<(String, int, String?)> offers) {
  final payload = {
    'v': 1,
    'chain': 'rewe',
    'source_url': 'https://www.rewe.de/angebote/',
    'captured_at': '2026-11-25T10:00:00.000Z',
    'valid_from': '2026-11-23',
    'valid_to': '2026-11-28',
    'offers': [
      for (final (title, cents, info) in offers) {'title': title, 'price_cents': cents, 'unit_info': info},
    ],
  };
  return OfferImportService.parsePayload(base64Url.encode(utf8.encode(json.encode(payload))))!;
}

ImportCandidate _one(String title, int cents, String? info) => _batch([(title, cents, info)]).candidates.single;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final day = DateTime.utc(2026, 11, 25, 12);

  setUpAll(CatalogService.loadCatalog);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PreferencesStorage.simulateReload();
    await OfferImportService.loadMappings();
    WalletService.setImportedOffers(const []);
  });

  /// (Titel, Cent, Angabe, Katalogprodukt, vorausgewählt?)
  void check(String title, int cents, String? info, String product, bool counts) {
    test('$title · $info → ${counts ? 'zählt' : 'zählt nicht'}', () {
      final batch = _batch([(title, cents, info)]);
      final c = batch.candidates.single;
      expect(c.product?.name, product);
      expect(c.selected, counts, reason: 'Vorauswahl');
      // Auch von Hand angehakt wird aus der falschen Menge kein Packungspreis
      c.selected = true;
      final offer = OfferImportService.toOffers(batch).single;
      expect(offer.productId, counts ? c.product!.id : isNull);
      WalletService.setImportedOffers([offer]);
      final price = OptimizerService.unitPrice(c.product!, SupermarketChain.rewe, day);
      expect(price, counts ? cents : c.product!.getPriceForChain('rewe'));
      final note = c.warning(SupermarketChain.rewe) ?? '';
      expect(note.contains('Menge passt nicht'), !counts);
    });
  }

  group('andere Menge', () {
    const huhn = 'Hähnchenbrustfilet 600g', cola = 'Coca-Cola Original 1,5L';
    check('Hähnchenbrustfilet', 99, 'je 100 g', huhn, false);
    check('Hähnchenbrustfilet', 99, 'je 100 g, (1 kg = 9,90 €)', huhn, false);
    check('Hähnchenbrustfilet', 99, 'ca. 600-g-Pckg., je 100 g', huhn, false);
    check('Hähnchenbrustfilet', 99, '100 g = 0,99 €', huhn, false);
    check('Hähnchenbrustfilet', 499, 'je 1 kg', huhn, false);
    check('Coca-Cola 12 x 1 l', 1099, null, cola, false);
    check('Coca-Cola', 1099, '12 x 1 l', cola, false);
    check('Coca-Cola', 1099, 'versch. Sorten, je 12 x 1-l-Fl.-Kasten, (1 l = 0,92 €), zzgl. 3,30 € Pfand', cola, false);
    check('Coca-Cola', 79, 'je 330-ml-Dose', cola, false);
  });

  group('passende oder keine Menge', () {
    const huhn = 'Hähnchenbrustfilet 600g', cola = 'Coca-Cola Original 1,5L';
    check('Hähnchenbrustfilet', 499, 'je 600-g-Pckg., (1 kg = 8,32 €)', huhn, true);
    check('Hähnchenbrustfilet', 499, '0,6 kg (8,32 € je 1 kg)', huhn, true);
    check('Hähnchenbrustfilet', 499, 'je 500 - 700-g-Pckg.', huhn, true);
    check('Hähnchenbrustfilet', 499, 'je 400-g- oder 600-g-Pckg.', huhn, true);
    check('Hähnchenbrustfilet', 499, null, huhn, true);
    check('Hähnchenbrustfilet', 499, '1 kg = 8,32 €', huhn, true);
    check('Hähnchenbrustfilet', 499, '+0,50 € REWE Bonus', huhn, true);
    check('Coca-Cola', 99, 'je 1,5-l-Fl., (1 l = 0,66 €), zzgl. 0,25 € Pfand', cola, true);
    check('Coca-Cola', 99, 'je 1.500 ml', cola, true);
  });

  test('Sahne in ml gilt wie Gramm, Müllbeutel in Litern sind keine Packungsgröße', () {
    expect(_one('Schlagsahne', 79, 'je 200-ml-Becher').selected, isTrue);
    expect(_one('Schlagsahne', 79, 'je 500-ml-Becher').selected, isFalse);
    final bags = _one('Müllbeutel mit Zugband 35L 30er', 99, null);
    expect(bags.product?.name, contains('35L'));
    expect(bags.selected, isTrue);
  });

  test('bestätigte Zuordnung: ähnliche Größe im Titel zählt, ein Kasten nicht', () {
    final skyr = CatalogService.products.firstWhere((p) => p.name.startsWith('Skyr Natur'));
    ImportCandidate pick(String title) => _one(title, 149, null)
      ..product = skyr
      ..confirmed = true;
    expect(pick('MILBONA SKYR NAT. 450G').isPackPrice, isTrue);
    expect(pick('MILBONA SKYR NAT. 6 x 450G').isPackPrice, isFalse);
  });

  test('von Hand angehakt: in „Anpassen“ steht die Menge des Angebots', () {
    final batch = _batch([('Coca-Cola', 1099, 'je 12 x 1-l-Fl.-Kasten, (1 l = 0,92 €)')]);
    batch.candidates.single.selected = true;
    final products = OfferProducts.build(OfferImportService.toOffers(batch), day).values.expand((p) => p);
    expect(products.map((p) => (p.quantityAmount, p.quantityUnit)), [(12.0, 'l')]);
  });

  test('Kassenbon: Vorauswahl unverändert', () {
    final raw = {
      'v': 1, 'chain': 'rewe', 'kind': 'receipt', 'valid_from': '2026-11-24', 'valid_to': '2026-11-24', //
      'offers': [{'title': 'Hähnchenbrustfilet', 'price_cents': 598, 'unit_info': '452 g'}],
    };
    final batch = OfferImportService.parsePayload(base64Url.encode(utf8.encode(json.encode(raw))))!;
    expect(batch.candidates.single.selected, isTrue);
    expect(batch.candidates.single.learnableCents, isNull);
  });

  test('früher automatisch gemerkte Zuordnung umgeht die Prüfung nicht', () async {
    final first = _batch([('Coca-Cola 12 x 1 l', 1099, null)]);
    first.candidates.single.selected = true;
    await OfferImportService.saveOffers(first, now: day);
    await OfferImportService.loadMappings();
    expect(_one('Coca-Cola 12 x 1 l', 1099, null).selected, isFalse);
  });
}
