// Arbeitsroute: Einkauf auf dem Weg zwischen Zuhause und Arbeit (Gates G1, G2, G7).
import 'package:einkaufs_optimierer/core/models/list_item.dart';
import 'package:einkaufs_optimierer/core/models/product.dart';
import 'package:einkaufs_optimierer/core/models/store.dart';
import 'package:einkaufs_optimierer/core/models/user_preferences.dart';
import 'package:einkaufs_optimierer/core/services/known_price_service.dart';
import 'package:einkaufs_optimierer/core/services/location_service.dart';
import 'package:einkaufs_optimierer/core/services/optimizer_service.dart';
import 'package:flutter_test/flutter_test.dart';

// Zuhause im Westen, Arbeit ~14 km östlich auf derselben Breite.
const home = UserLocation(latitude: 50.0, longitude: 7.0);
const work = UserLocation(latitude: 50.0, longitude: 7.2);

Store _s(String id, SupermarketChain c, double lon, {double lat = 50.0, String? hours}) => Store(
      id: id,
      chain: c,
      name: id,
      address: 'Weg',
      latitude: lat,
      longitude: lon,
      openingHours: hours,
    );

// Auf dem Weg: Lidl früh, dm in der Mitte, REWE spät
final lidl = _s('lidl-weg', SupermarketChain.lidl, 7.05);
final dm = _s('dm-weg', SupermarketChain.dm, 7.10);
final rewe = _s('rewe-weg', SupermarketChain.rewe, 7.15);
// Weit ab vom Weg (~22 km nördlich), überall billig
final nettoFar = _s('netto-weit', SupermarketChain.netto, 7.10, lat: 50.2);
// Auf dem Weg, abends zu
final nettoClosed = _s('netto-zu', SupermarketChain.netto, 7.12, hours: 'Mo-Fr 08:00-09:00');

// Ungewöhnliche Namen, damit keine Wochenangebote greifen
const a = Product(id: 'ca', gtinBarcode: '1', name: 'Zzweg Alpha', prices: {'lidl': 100, 'rewe': 400, 'dm': 400, 'netto': 10});
const b = Product(id: 'cb', gtinBarcode: '2', name: 'Zzweg Beta', prices: {'lidl': 400, 'rewe': 100, 'dm': 400, 'netto': 10});
const c = Product(id: 'cc', gtinBarcode: '3', name: 'Zzweg Gamma', prices: {'lidl': 400, 'rewe': 400, 'dm': 100, 'netto': 10});

ShoppingListItem _item(Product p) => ShoppingListItem(id: p.id, listId: 'l', rawText: p.name, matchedProduct: p);

// Montag 18:00
final evening = DateTime(2026, 11, 30, 18, 0);

Future<dynamic> run(
  List<Product> products, {
  TripFrame? frame,
  int maxStops = 3,
  List<Store>? stores,
}) =>
    OptimizerService.optimizeShoppingList(
      userLocation: home,
      items: [for (final p in products) _item(p)],
      preferences: UserPreferences(maxStops: maxStops, searchRadiusMeters: 5000, categoryStorePreferences: const {}),
      availableStores: stores ?? [lidl, dm, rewe, nettoFar, nettoClosed],
      excludedStoreIds: const {},
      now: evening,
      frame: frame,
    );

void main() {
  // Nur echte Preise lösen einen weiteren Stopp aus: Testpreise als Händlermeldung
  setUpAll(() => KnownPriceService.setForTest([
        for (final p in [a, b, c])
          for (final e in p.prices.entries)
            KnownPrice(p.id, SupermarketChain.values.byName(e.key), e.value, DateTime(2026, 11, 1), 'https://example.org'),
      ]));

  group('G1 Umweg statt Hin-und-zurück', () {
    test('Start = Ziel rechnet wie bisher (ohne Rahmen)', () async {
      final stores = [lidl, rewe];
      final plain = await run([a, b], stores: stores, maxStops: 2);
      final framed = await run([a, b], stores: stores, maxStops: 2, frame: TripFrame.roundTrip(home));
      expect(framed.summary.totalRouteDistanceMeters, plain.summary.totalRouteDistanceMeters);
      expect(framed.summary.totalTravelCents, plain.summary.totalTravelCents);
      expect(framed.isCommute, isFalse);
    });

    test('Markt direkt auf dem Weg kostet (fast) keinen Umweg', () async {
      final r = await run([a], maxStops: 1, frame: TripFrame.commute(home, work, departure: evening));
      expect(r.isCommute, isTrue);
      expect(r.stops.single.storeId, 'lidl-weg');
      expect(r.summary.totalRouteDistanceMeters, lessThan(50));
      expect(r.summary.totalTravelCents, 0);
    });

    test('ab Zuhause und zurück kostet derselbe Markt deutlich mehr', () async {
      final r = await run([a], maxStops: 1, stores: [lidl], frame: TripFrame.roundTrip(home));
      // Hin und zurück je ~3,6 km
      expect(r.summary.totalRouteDistanceMeters, greaterThan(7000));
    });
  });

  group('G2 bis zu 3 Stopps, Reihenfolge, Korridor', () {
    test('Hinweg: drei Stopps in Wegrichtung', () async {
      final r = await run([a, b, c], frame: TripFrame.commute(home, work, departure: evening));
      expect(r.stops.map((s) => s.storeId), ['lidl-weg', 'dm-weg', 'rewe-weg']);
      expect(r.summary.totalTravelCents, 0, reason: 'alle auf der Linie');
    });

    test('Rückweg: dieselben Märkte umgekehrt', () async {
      final r = await run([a, b, c], frame: TripFrame.commute(work, home, departure: evening));
      expect(r.stops.map((s) => s.storeId), ['rewe-weg', 'dm-weg', 'lidl-weg']);
    });

    test('maxStops begrenzt', () async {
      final r = await run([a, b, c], maxStops: 2, frame: TripFrame.commute(home, work, departure: evening));
      expect(r.stops.length, lessThanOrEqualTo(2));
    });

    test('Markt weit ab vom Weg kommt nicht in Frage, auch wenn billig', () async {
      final r = await run([a, b, c], frame: TripFrame.commute(home, work, departure: evening));
      expect(r.stops.map((s) => s.storeId), isNot(contains('netto-weit')));
    });

    test('Markt, der laut Öffnungszeiten zu ist, fällt raus', () async {
      final r = await run([a, b, c], frame: TripFrame.commute(home, work, departure: evening));
      expect(r.stops.map((s) => s.storeId), isNot(contains('netto-zu')));
      // morgens um 8:30 hat er offen und ist billig
      final morning = DateTime(2026, 11, 30, 8, 30);
      final m = await run([a, b, c], frame: TripFrame.commute(home, work, departure: morning));
      expect(m.stops.map((s) => s.storeId), contains('netto-zu'));
    });

    test('ohne Markt im Korridor: verständlicher Fehler', () async {
      expect(
        run([a], stores: [nettoFar], frame: TripFrame.commute(home, work, departure: evening)),
        throwsA(predicate((e) => e.toString().contains('Umweg'))),
      );
    });
  });

  test('3 Stopps hin und zurück: Reihenfolge wird optimiert (Prüfer-Fund)', () async {
    // Zuhause in der Mitte, Märkte im Dreieck: die Reihenfolge entscheidet über die Strecke
    const mid = UserLocation(latitude: 50.0, longitude: 7.1);
    final w = _s('w', SupermarketChain.lidl, 7.05);
    final n = _s('n', SupermarketChain.dm, 7.1, lat: 50.03);
    final e = _s('e', SupermarketChain.rewe, 7.15);
    final r = await OptimizerService.optimizeShoppingList(
      userLocation: mid,
      items: [for (final p in [a, b, c]) _item(p)],
      preferences: const UserPreferences(maxStops: 3, searchRadiusMeters: 9000, categoryStorePreferences: {}),
      availableStores: [e, w, n],
      excludedStoreIds: const {},
      now: evening,
    );
    final ids = r.stops.map((s) => s.storeId).toList();
    expect(ids.length, 3);
    // Kürzeste Runde: n liegt zwischen w und e, nie w→e→n oder e→w→n
    expect(ids[1], 'n');
  });

  group('G7 Straßenentfernung oder ehrliche Schätzung', () {
    test('ohne Straßendaten: geschätzt markiert, Luftlinie × 1,3', () async {
      final r = await run([a], maxStops: 1, stores: [lidl], frame: TripFrame.commute(home, work, departure: evening));
      expect(r.distanceEstimated, isTrue);
    });

    test('mit Straßendaten: diese zählen, nicht geschätzt', () async {
      // Feste Straßenwerte: Start→Lidl 4 km, Lidl→Ziel 12 km, direkt 14 km → Umweg 2 km
      double? road(double la1, double lo1, double la2, double lo2) {
        bool at(double la, double lo, double x, double y) => (la - x).abs() < 1e-6 && (lo - y).abs() < 1e-6;
        if (at(la1, lo1, 50.0, 7.0) && at(la2, lo2, 50.0, 7.05)) return 4000;
        if (at(la1, lo1, 50.0, 7.05) && at(la2, lo2, 50.0, 7.2)) return 12000;
        if (at(la1, lo1, 50.0, 7.0) && at(la2, lo2, 50.0, 7.2)) return 14000;
        return null;
      }

      final r = await run([a], maxStops: 1, stores: [lidl], frame: TripFrame.commute(home, work, roadDistance: road, departure: evening));
      expect(r.distanceEstimated, isFalse);
      expect(r.summary.totalRouteDistanceMeters, 2000);
      expect(r.summary.totalTravelCents, 60, reason: '2 km × 30 ct');
    });

    test('fehlt eine Straßenstrecke, gilt die Route als geschätzt (Prüfer-Fund)', () async {
      double? partial(double la1, double lo1, double la2, double lo2) => (lo1 == 7.0 && lo2 == 7.05) ? 4000 : null;
      final r = await run([a], maxStops: 1, stores: [lidl], frame: TripFrame.commute(home, work, roadDistance: partial, departure: evening));
      expect(r.distanceEstimated, isTrue);
    });
  });
}

