// Planung für eine spätere Abfahrt: Angebote und Prospekte zählen nur, wenn sie
// dann gelten. Ohne gewählte Abfahrt gilt jetzt.
import 'package:einkaufs_optimierer/core/models/list_item.dart';
import 'package:einkaufs_optimierer/core/models/loyalty_wallet.dart';
import 'package:einkaufs_optimierer/core/models/optimization_result.dart';
import 'package:einkaufs_optimierer/core/models/price_info.dart';
import 'package:einkaufs_optimierer/core/models/product.dart';
import 'package:einkaufs_optimierer/core/models/store.dart';
import 'package:einkaufs_optimierer/core/models/user_preferences.dart';
import 'package:einkaufs_optimierer/core/services/known_price_service.dart';
import 'package:einkaufs_optimierer/core/services/leaflet_price_service.dart';
import 'package:einkaufs_optimierer/core/services/location_service.dart';
import 'package:einkaufs_optimierer/core/services/optimizer_service.dart';
import 'package:einkaufs_optimierer/core/services/wallet_service.dart';
import 'package:flutter_test/flutter_test.dart';

const home = UserLocation(latitude: 50.0, longitude: 7.0);
const work = UserLocation(latitude: 50.0, longitude: 7.2);
const sued = SupermarketChain.aldi_sued, rewe = SupermarketChain.rewe;

// Ungewöhnlicher Name, damit kein echtes Angebot greift
const item = Product(id: 'reisetag', gtinBarcode: '1', name: 'Zzreise Alpha', prices: {'aldi_sued': 200, 'rewe': 200});

Store _store(SupermarketChain c, double lon) =>
    Store(id: c.name, chain: c, name: c.name, address: 'Weg', latitude: 50.0, longitude: lon);

// Sonntag 20 Uhr, Abfahrt Montag 7:30
final sunday = DateTime(2026, 11, 29, 20);
final monday = DateTime(2026, 11, 30, 7, 30);
final fromMonday = (DateTime(2026, 11, 30), DateTime(2026, 12, 5, 23, 59));
final untilSunday = (DateTime(2026, 11, 23), DateTime(2026, 11, 29, 23, 59));

WeeklyOffer _offer(SupermarketChain c, int cents, (DateTime, DateTime) span) => WeeklyOffer(
      id: 'reisetag-${c.name}-$cents',
      chain: c,
      productName: item.name,
      title: item.name,
      discountPriceCents: cents,
      regularPriceCents: 200,
      discountPercent: 50,
      validFrom: span.$1,
      validTo: span.$2,
      productId: item.id,
    );

Future<OptimizationResult> _plan({DateTime? departure, bool commute = true, List<Store>? fixedRoute}) =>
    OptimizerService.optimizeShoppingList(
      userLocation: home,
      items: [ShoppingListItem(id: 'i', listId: 'l', rawText: item.name, matchedProduct: item)],
      preferences: const UserPreferences(maxStops: 1, searchRadiusMeters: 9000, categoryStorePreferences: {}),
      availableStores: [_store(sued, 7.05), _store(rewe, 7.06)],
      excludedStoreIds: const {},
      fixedRoute: fixedRoute,
      now: sunday,
      frame: commute ? TripFrame.commute(home, work, departure: departure) : null,
    );

void _setOffers(List<WeeklyOffer> offers) => WalletService.weeklyOffers
  ..clear()
  ..addAll(offers);

void main() {
  late List<WeeklyOffer> before;
  setUp(() {
    before = List.of(WalletService.weeklyOffers);
    KnownPriceService.setForTest([
      for (final c in [sued, rewe]) KnownPrice(item.id, c, 200, DateTime(2026, 11, 1), 'https://example.org'),
    ]);
  });
  tearDown(() {
    _setOffers(before);
    LeafletPriceService.setForTest({}, null);
    KnownPriceService.setForTest(const []);
  });

  test('Angebot ab Montag zählt für die Abfahrt am Montag', () async {
    _setOffers([_offer(rewe, 99, fromMonday)]);
    final r = await _plan(departure: monday);
    expect(r.stops.single.chain, rewe);
    expect(r.summary.totalBasketPriceCents, 99);
    expect(r.stops.single.items.single.price!.origin, PriceOrigin.offer);
  });

  test('Angebot bis Sonntag zählt am Montag nicht mehr', () async {
    _setOffers([_offer(rewe, 99, untilSunday)]);
    expect((await _plan(departure: monday)).summary.totalBasketPriceCents, 200);
  });

  test('auch bei selbst gewählten Märkten', () async {
    _setOffers([_offer(rewe, 99, fromMonday), _offer(sued, 89, untilSunday)]);
    expect((await _plan(departure: monday, fixedRoute: [_store(rewe, 7.06)])).summary.totalBasketPriceCents, 99);
    expect((await _plan(departure: monday, fixedRoute: [_store(sued, 7.05)])).summary.totalBasketPriceCents, 200);
  });

  test('ohne gewählte Abfahrt gilt jetzt', () async {
    _setOffers([_offer(rewe, 99, fromMonday), _offer(sued, 149, untilSunday)]);
    expect((await _plan()).summary.totalBasketPriceCents, 149);
    expect((await _plan(commute: false)).summary.totalBasketPriceCents, 149);
  });

  test('Prospekt: Zeitraum nach der Abfahrt', () async {
    LeafletPriceService.setForTest({
      '${item.id}|aldi_sued': [LeafletPrice(149, DateTime(2026, 11, 23), DateTime(2026, 11, 29)), LeafletPrice(99, DateTime(2026, 11, 30), DateTime(2026, 12, 5))],
    }, sunday);
    expect((await _plan(departure: monday)).summary.totalBasketPriceCents, 99);
    expect((await _plan()).summary.totalBasketPriceCents, 149);
  });

  test('Prospekt: die 24 Stunden nach dem Abruf zählen ab jetzt, nicht ab der Abfahrt', () async {
    LeafletPriceService.setForTest({
      '${item.id}|aldi_sued': [LeafletPrice(99, DateTime(2026, 11, 23), DateTime(2026, 12, 5))],
    }, DateTime(2026, 11, 29, 6)); // 14 Stunden alt, bei der Abfahrt über 24
    expect((await _plan(departure: monday)).summary.totalBasketPriceCents, 99);
    LeafletPriceService.setForTest({
      '${item.id}|aldi_sued': [LeafletPrice(99, DateTime(2026, 11, 23), DateTime(2026, 12, 5))],
    }, DateTime(2026, 11, 28, 6));
    expect((await _plan(departure: monday)).summary.totalBasketPriceCents, 200, reason: 'zu alt');
  });
}
