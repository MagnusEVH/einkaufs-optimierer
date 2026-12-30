// Echte Preise: Herkunft und Datum, Rangfolge, Schätzwerte, Prospekte,
// Bonpreise, Speicher mit Version und die eingecheckten Händlermeldungen.

import 'dart:convert';
import 'dart:io';

import 'package:einkaufs_optimierer/core/models/price_info.dart';
import 'package:einkaufs_optimierer/core/models/product.dart';
import 'package:einkaufs_optimierer/core/models/store.dart';
import 'package:einkaufs_optimierer/core/services/catalog_service.dart';
import 'package:einkaufs_optimierer/core/services/chain_offer_service.dart';
import 'package:einkaufs_optimierer/core/services/community_price_service.dart';
import 'package:einkaufs_optimierer/core/services/known_price_service.dart';
import 'package:einkaufs_optimierer/core/services/leaflet_price_service.dart';
import 'package:einkaufs_optimierer/core/services/observed_price_service.dart';
import 'package:einkaufs_optimierer/core/services/offer_import_service.dart';
import 'package:einkaufs_optimierer/core/services/open_price_service.dart';
import 'package:einkaufs_optimierer/core/services/optimizer_service.dart';
import 'package:einkaufs_optimierer/core/services/preferences_storage.dart';
import 'package:einkaufs_optimierer/core/services/price_match.dart';
import 'package:einkaufs_optimierer/core/widgets/price_origin_label.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

final now = DateTime(2026, 12, 26, 12);
const lidl = SupermarketChain.lidl, rewe = SupermarketChain.rewe, sued = SupermarketChain.aldi_sued;

Product product(String name) => CatalogService.products.firstWhere((p) => p.name == name);
KnownPrice notice(Product p, SupermarketChain c, int cents, DateTime from) => KnownPrice(p.id, c, cents, from, 'https://www.presseportal.de/pm/1');
ObservedPrice bon(Product p, SupermarketChain c, int cents, DateTime day) =>
    ObservedPrice(productId: p.id, chain: c, priceCents: cents, date: day, source: 'Bon', rawText: p.name);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => CatalogService.loadCatalog());
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PreferencesStorage.simulateReload();
    await ObservedPriceService.load();
    KnownPriceService.setForTest(const []);
    OpenPriceService.setForTest({});
    CommunityPriceService.setForTest({});
    LeafletPriceService.setForTest({}, null);
  });

  group('Herkunft und Rang', () {
    test('ohne echte Preise: geschätzt aus dem Katalog', () {
      final p = OptimizerService.priceOf(product('Skyr Natur 500g'), lidl, now)!;
      expect(p.isReal, isFalse);
      expect(p.label, 'geschätzt');
    });

    test('Händlermeldung mit Datum; die neuere Angabe gewinnt', () async {
      final skyr = product('Skyr Natur 500g');
      KnownPriceService.setForTest([notice(skyr, lidl, 119, DateTime(2026, 12, 7))]);
      expect(OptimizerService.priceOf(skyr, lidl, now)!.label, 'Händlermeldung 7.12.');
      OpenPriceService.setForTest({'${skyr.id}|lidl': OpenPrice(149, 1, DateTime(2026, 10, 1))});
      expect(OptimizerService.unitPrice(skyr, lidl, now), 119, reason: 'Open Prices ist älter');
      OpenPriceService.setForTest({'${skyr.id}|lidl': OpenPrice(109, 1, DateTime(2026, 12, 20))});
      expect(OptimizerService.priceOf(skyr, lidl, now)!.label, 'Open Prices 20.12.');
      await ObservedPriceService.add([bon(skyr, lidl, 99, DateTime(2026, 12, 12))], now: now);
      expect(OptimizerService.priceOf(skyr, lidl, now)!.label, 'Bon 12.12.');
    });

    test('nach 180 Tagen ist eine Händlermeldung nur noch ein Schätzwert', () {
      final skyr = product('Skyr Natur 500g');
      KnownPriceService.setForTest([notice(skyr, lidl, 119, DateTime(2026, 5, 1))]);
      final p = OptimizerService.priceOf(skyr, lidl, now)!;
      expect((p.cents, p.isReal), (119, false));
    });

    test('Schätzwert ist der Median echter Preise anderer Ketten', () {
      final skyr = product('Skyr Natur 500g');
      KnownPriceService.setForTest([
        notice(skyr, sued, 111, DateTime(2026, 12, 1)),
        notice(skyr, SupermarketChain.aldi_nord, 113, DateTime(2026, 12, 1)),
        notice(skyr, SupermarketChain.netto, 115, DateTime(2026, 12, 1)),
      ]);
      final p = OptimizerService.priceOf(skyr, rewe, now)!;
      expect((p.cents, p.isReal), (113, false));
    });

    test('gespeicherter Einkauf behält die Herkunft, fremde Links fallen weg', () {
      final p = PriceInfo(199, PriceOrigin.notice, date: DateTime(2026, 12, 7), sourceUrl: 'https://example.org');
      final back = PriceInfo.tryParse(jsonDecode(jsonEncode(p.toJson())))!;
      expect((back.label, back.sourceUrl), (p.label, p.sourceUrl));
      expect(PriceInfo.tryParse({'cents': 1, 'origin': 'notice', 'source_url': 'javascript:x'})!.sourceUrl, isNull);
      expect(PriceInfo.tryParse(null), isNull);
    });

    testWidgets('Prospektpreis ist ein Link (Pflicht), geschätzt nicht', (t) async {
      await t.pumpWidget(MaterialApp(
        home: Scaffold(body: Column(children: [
          PriceOriginLabel(PriceInfo(99, PriceOrigin.leaflet, validUntil: DateTime(2026, 12, 31), sourceUrl: ChainOffer.attributionUrl)),
          const PriceOriginLabel(PriceInfo.estimate(99)),
        ])),
      ));
      expect(find.widgetWithText(InkWell, 'Prospekt (PrijsProfeet) bis 31.12.'), findsOneWidget);
      expect(find.widgetWithText(InkWell, 'geschätzt'), findsNothing);
    });
  });

  test('Medienberichte heißen nicht Händlermeldung', () {
    PriceInfo from(String url) => PriceInfo(99, PriceOrigin.notice, date: DateTime(2026, 11, 17), sourceUrl: url);
    expect(from('https://www.agrarheute.com/x').label, 'Pressebericht 17.11.');
    expect(from('https://www.aldi-sued.de/newsroom').label, 'Händlermeldung 17.11.');
    expect(from('https://presseportal.de.example.org/x').label, 'Pressebericht 17.11.');
  });

  group('Prospekte', () {
    ChainOffer offer(String retailer, String quantity, {String until = '2026-12-31'}) => ChainOffer.fromJson({
          'id': '$retailer$quantity$until', 'retailer': retailer, 'name': 'Skyr Natur', 'brand': 'Milsani', 'quantity': quantity, //
          'price_cents': 77, 'valid_from': '2026-12-21', 'valid_until': until, 'fetched_at': '2026-12-26T06:00:00Z',
        })!;

    test('nur sichere Treffer, Netto (Nord) nie als Netto Marken-Discount', () {
      final skyr = product('Skyr Natur 500g');
      final m = LeafletPriceService.match([offer('aldi_sued', '500 g'), offer('aldi_nord', '1 kg'), offer('netto_de', '500 g')]);
      expect(m.keys, ['${skyr.id}|aldi_sued']);
    });

    test('zählt im Zeitraum und höchstens 24 Stunden nach dem Abruf', () {
      final skyr = product('Skyr Natur 500g');
      LeafletPriceService.setForTest(LeafletPriceService.match([offer('aldi_sued', '500 g')]), now);
      expect(OptimizerService.priceOf(skyr, sued, now)!.origin, PriceOrigin.leaflet);
      expect(OptimizerService.priceOf(skyr, sued, now.add(const Duration(hours: 25)))!.origin, PriceOrigin.estimate);
      LeafletPriceService.setForTest(LeafletPriceService.match([offer('aldi_sued', '500 g', until: '2026-12-24')]), now);
      expect(OptimizerService.priceOf(skyr, sued, now)!.origin, PriceOrigin.estimate, reason: 'abgelaufen');
    });
  });

  group('Bonpreise', () {
    ImportCandidate line(String name, int cents, {String? info, String? per, bool discounted = false}) => ImportCandidate(
        title: name, priceCents: cents, unitInfo: info, pricePer: per, discounted: discounted, product: product(name), selected: true);

    test('Kilopreis wird auf die Packung umgerechnet', () {
      expect(line('Zwiebeln gelb 1kg', 129, info: '0,8 kg à 1,29 €/kg', per: 'kg').learnableCents, 129);
      expect(line('Rote Zwiebeln 500g', 198, info: '0,452 kg à 1,98 €/kg', per: 'kg').learnableCents, 99);
      expect(line('Frische Vollmilch 3,5% 1L', 198, per: 'kg').learnableCents, isNull, reason: 'kg passt nicht zu Litern');
    });

    test('Rabattpreis wird nicht als Normalpreis gemerkt, Stückzahl stört nicht', () {
      final rabatt = line('Skyr Natur 500g', 99, info: 'mit Rabatt', discounted: true);
      expect(rabatt.learnableCents, isNull);
      expect(rabatt.learnNote, contains('Rabatt'));
      expect(line('Skyr Natur 500g', 129, info: '2 Stk à 1,29 €/Stk').learnableCents, 129);
    });
  });

  group('Speicher mit Version', () {
    Map<String, dynamic> snapshot(String v, int cents) => {
          'v': v,
          'chains': ['lidl'],
          'p': [
            ['4056489000001', 'Skyr Natur', 'Milbona', '500 g', [[0, cents, 3, '2026-12-20']]],
          ],
        };
    Future<List<OpenPriceRow>> never() async => fail('Tabelle darf nicht gelesen werden');

    test('erst laden, dann nur noch nach der Version fragen', () async {
      final skyr = product('Skyr Natur 500g');
      final asked = <String?>[];
      await OpenPriceService.loadFrom(rpc: (h) async { asked.add(h); return snapshot('a', 129); }, table: never, now: now);
      OpenPriceService.setForTest({}); // App neu gestartet
      await OpenPriceService.loadFrom(rpc: (h) async { asked.add(h); return {'v': 'a', 'same': true}; }, table: never, now: now);
      expect(asked, [null, 'a']);
      expect(OpenPriceService.of(skyr.id, lidl)?.medianCents, 129);
      await OpenPriceService.loadFrom(rpc: (h) async => snapshot('b', 119), table: never, now: now);
      expect(OpenPriceService.of(skyr.id, lidl)?.medianCents, 119);
      // offline: alter Stand bleibt
      await OpenPriceService.loadFrom(rpc: (h) async => throw const SocketException('offline'), table: never, now: now);
      expect(OpenPriceService.of(skyr.id, lidl)?.medianCents, 119);
    });

    test('nach der alten Regel gerechnete Preise werden neu geholt', () async {
      final skyr = product('Skyr Natur 500g');
      await PreferencesStorage.saveJson('open-prices', {
        'v': 'a',
        'stamp': matchStamp(), // Kennung vor der 30-Tage-Regel
        'p': {'${skyr.id}|lidl': [89, 2, '2026-11-30T00:00:00.000']},
      });
      final asked = <String?>[];
      await OpenPriceService.loadFrom(rpc: (h) async { asked.add(h); return snapshot('a', 79); }, table: never, now: now);
      expect(asked, [null], reason: 'mit Version würde der Server „unverändert“ melden');
      expect(OpenPriceService.of(skyr.id, lidl)?.medianCents, 79);
    });

    test('Server ohne neue Schnittstelle: Rückfall auf die Tabelle', () async {
      await OpenPriceService.loadFrom(
        rpc: (h) async => throw const PostgrestException(message: 'x', code: 'PGRST202'),
        table: () async => [
          OpenPriceRow(name: 'Skyr Natur', brand: 'ja!', quantity: '500 g', chain: 'rewe', priceCents: 139, observedOn: DateTime(2026, 12, 20)),
        ],
        now: now,
      );
      expect(OpenPriceService.of(product('Skyr Natur 500g').id, rewe)?.medianCents, 139);
    });
  });

  test('known_prices.json: Artikel, Kette, Quelle, Datum stimmen, nichts doppelt', () {
    final data = jsonDecode(File('assets/known_prices.json').readAsStringSync()) as Map<String, dynamic>;
    final sources = (data['sources'] as List).cast<String>();
    final ids = {for (final p in CatalogService.products) p.id};
    final seen = <String>{};
    for (final p in (data['prices'] as List).cast<Map<String, dynamic>>()) {
      final key = '${p['product_id']}|${p['chain']}';
      expect(ids, contains(p['product_id']));
      expect(SupermarketChain.pricedChains.map((c) => c.name), contains(p['chain']));
      expect(p['price_cents'], inInclusiveRange(10, 10000), reason: key);
      expect(sources[p['source'] as int], startsWith('https://'));
      expect(p['valid_from'], matches(RegExp(r'^20\d\d-\d\d-\d\d$')));
      expect(seen.add(key), isTrue, reason: 'doppelt: $key');
    }
    expect(KnownPriceService.parse(jsonEncode(data)), hasLength(seen.length));
  });
}
