// Gemeinschaftspreise: Region, Teilen nur mit Einwilligung, Laden, Rangfolge
// im Optimierer (eigener Bon > Gemeinschaft > Katalog), Schalter im Profil.

import 'package:einkaufs_optimierer/core/models/product.dart';
import 'package:einkaufs_optimierer/core/models/store.dart';
import 'package:einkaufs_optimierer/core/services/community_price_service.dart';
import 'package:einkaufs_optimierer/core/services/observed_price_service.dart';
import 'package:einkaufs_optimierer/core/services/optimizer_service.dart';
import 'package:einkaufs_optimierer/features/profile/price_sharing_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeCommunityApi extends CommunityPriceApi {
  bool on;
  bool consent;
  String? zipValue;
  List<Map<String, dynamic>> rows;
  final shared = <List<Map<String, dynamic>>>[];
  String? fetchedRegion;
  FakeCommunityApi({this.on = true, this.consent = false, this.zipValue, this.rows = const []});

  @override
  bool get available => on;
  @override
  Future<List<Map<String, dynamic>>> fetch(String? region) async {
    fetchedRegion = region;
    return rows;
  }

  @override
  Future<bool> enabled() async => consent;
  @override
  Future<void> setEnabled(bool v) async => consent = v;
  @override
  Future<int> share(List<Map<String, dynamic>> items) async {
    shared.add(items);
    return items.length;
  }

  @override
  Future<String?> zip() async => zipValue;
}

final day = DateTime(2026, 12, 18);
ObservedPrice obs(String id, int cents) =>
    ObservedPrice(productId: id, chain: SupermarketChain.rewe, priceCents: cents, date: day, source: 'Kassenbon REWE 18.12.', rawText: 'MILCH');

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CommunityPriceService.setForTest({});
  });

  test('regionOf und shareItems', () {
    expect(regionOf('55411'), '55');
    expect(regionOf('5541'), isNull);
    expect(regionOf(null), isNull);
    final items = shareItems([obs('milch-1', 129)], '55');
    expect(items, [
      {'product_id': 'milch-1', 'chain': 'rewe', 'price_cents': 129, 'observed_on': '2026-12-18', 'region': '55'},
    ]);
    expect(shareItems([obs('a', 1)], null).single.containsKey('region'), isFalse);
    expect(shareItems(List.generate(150, (i) => obs('p$i', 100)), null).length, 100);
  });

  test('teilt nur mit Einwilligung und nur angemeldet', () async {
    final api = FakeCommunityApi(zipValue: '55411');
    CommunityPriceService.api = api;
    expect(await CommunityPriceService.shareIfEnabled([obs('milch-1', 129)]), 0);
    expect(api.shared, isEmpty);
    api.consent = true;
    expect(await CommunityPriceService.shareIfEnabled([obs('milch-1', 129)]), 1);
    expect(api.shared.single.single['region'], '55');
    api.on = false;
    expect(await CommunityPriceService.shareIfEnabled([obs('milch-1', 129)]), 0);
    expect(await CommunityPriceService.sharingEnabled(), isNull);
  });

  test('lädt Mediane für die Region, überspringt Unsinn', () async {
    final api = FakeCommunityApi(zipValue: '10115', rows: [
      {'product_id': 'milch-1', 'chain': 'rewe', 'median_cents': 134, 'contributors': 2, 'last_seen': '2026-12-18'},
      {'product_id': 'kaputt', 'chain': 'rewe', 'median_cents': 'x'},
    ]);
    CommunityPriceService.api = api;
    await CommunityPriceService.load();
    expect(api.fetchedRegion, '10');
    expect(CommunityPriceService.of('milch-1', SupermarketChain.rewe)?.medianCents, 134);
    expect(CommunityPriceService.of('kaputt', SupermarketChain.rewe), isNull);
    expect(CommunityPriceService.of('milch-1', SupermarketChain.lidl), isNull);
  });

  test('Optimierer: eigener Bon > Gemeinschaft > Katalog', () async {
    final prod = Product.fromJson({
      'id': 'milch-1',
      'name': 'Milch',
      'category': 'Milchprodukte',
      'unit': 'l',
      'prices': {'rewe': 159},
    });
    final now = DateTime(2026, 12, 18, 12);
    expect(OptimizerService.unitPrice(prod, SupermarketChain.rewe, now), 159, reason: 'Katalog');
    CommunityPriceService.setForTest({'milch-1|rewe': const CommunityPrice(134, 2, null)});
    expect(OptimizerService.unitPrice(prod, SupermarketChain.rewe, now), 134, reason: 'Gemeinschaft');
    await ObservedPriceService.add([obs('milch-1', 119)], now: now);
    expect(OptimizerService.unitPrice(prod, SupermarketChain.rewe, now), 119, reason: 'eigener Bon');
  });

  testWidgets('Schalter: ohne Konto unsichtbar, an/aus mit Hinweis', (t) async {
    CommunityPriceService.api = FakeCommunityApi(on: false);
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: PriceSharingTile())));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('price_sharing_toggle')), findsNothing);

    final api = FakeCommunityApi();
    CommunityPriceService.api = api;
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: PriceSharingTile(key: Key('neu')))));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('price_sharing_toggle')));
    await t.pumpAndSettle();
    expect(api.consent, isTrue);
    expect(find.textContaining('Danke'), findsOneWidget);
    await t.tap(find.byKey(const Key('price_sharing_toggle')));
    await t.pumpAndSettle();
    expect(api.consent, isFalse);
    expect(find.textContaining('gelöscht'), findsWidgets);
  });
}
