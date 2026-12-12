// Angebotsmelder: Anzeige im Angebote-Tab, Suche und Merken, Zuordnung der
// Treffer (wie die RLS-Regel), Texte zu Preis und Gültigkeit.

import 'package:einkaufs_optimierer/core/services/offer_watch_service.dart';
import 'package:einkaufs_optimierer/features/offer_alert/offer_alert_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final now = DateTime(2026, 11, 27, 10); // Freitag

OfferHit hit(int id, String chain, int cents,
        {String brand = 'Monster Energy',
        String product = 'Energy Drink',
        String zip = '55411',
        DateTime? from,
        DateTime? to,
        String? desc,
        DateTime? found}) =>
    OfferHit(
      offerId: id,
      brand: brand,
      product: product,
      zip: zip,
      chain: chain.toLowerCase(),
      chainName: chain,
      priceCents: cents,
      description: desc,
      validFrom: from ?? DateTime(2026, 11, 22),
      validTo: to ?? DateTime(2026, 11, 28),
      foundAt: found,
    );

class FakeOfferApi extends OfferWatchApi {
  final calls = <String>[];
  final watchList = <OfferWatch>[];
  List<OfferHit> hitList = [];
  List<OfferHit> historyList = [];
  List<OfferGroup> groups = [];
  String? zip;

  @override
  bool get available => true;
  @override
  Future<String?> savedZip() async => zip;
  @override
  Future<void> saveZip(String z) async => zip = z;
  @override
  Future<List<OfferWatch>> watches() async => List.of(watchList);
  @override
  Future<List<OfferHit>> hits() async => hitList;
  @override
  Future<List<OfferHit>> history() async => historyList;
  @override
  Future<List<OfferGroup>> search(String query, String zip) async {
    calls.add('search $query $zip');
    return groups;
  }

  @override
  Future<void> add(String brand, String product, String zip) async {
    calls.add('add $brand|$product|$zip');
    watchList.add(OfferWatch(id: 'w${watchList.length}', brand: brand, product: product, zip: zip, seenAt: now));
  }

  @override
  Future<void> remove(String id) async {
    calls.add('remove $id');
    watchList.removeWhere((w) => w.id == id);
  }

  @override
  Future<void> markSeen() async => calls.add('seen');
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Preiszeile: günstigster Preis, Ketten dazu, teurere gezählt', () {
    expect(offerLine([hit(1, 'REWE', 99), hit(2, 'EDEKA', 99), hit(3, 'trinkgut', 99)]),
        '0,99 € bei REWE, EDEKA und trinkgut');
    expect(offerLine([hit(1, 'REWE', 119), hit(2, 'Penny', 89)]), '0,89 € bei Penny (+1 teurer)');
    expect(validityLine([hit(1, 'REWE', 99)], now), 'bis Sa 28.11.');
    expect(validityLine([hit(1, 'ALDI', 75, from: DateTime(2026, 11, 30), to: DateTime(2026, 12, 5))], now), 'ab Mo 30.11.');
  });

  test('Zuordnung wie auf dem Server: genau Marke+Produkt, oder Marke enthält Begriff', () {
    final exact = OfferWatch(id: 'a', brand: 'Monster Energy', product: 'Energy Drink', zip: '55411', seenAt: now);
    final any = OfferWatch(id: 'b', brand: 'monster', product: '*', zip: '55411', seenAt: now);
    final monster = hit(1, 'REWE', 99);
    final monChery = hit(2, 'EDEKA', 329, brand: 'Ferrero', product: 'Mon Chéri');
    final truck = hit(3, 'REWE', 2499, brand: 'Dickie Toys', product: 'Monster Truck');
    final elsewhere = hit(4, 'REWE', 99, zip: '10115');
    expect([monster, monChery, truck, elsewhere].where(exact.matches), [monster]);
    expect([monster, monChery, truck, elsewhere].where(any.matches), [monster], reason: 'Truck: Marke ist Dickie Toys');
    expect(any.label, 'Alles von „monster“');
    expect(hit(1, 'REWE', 99, desc: 'versch. Sorten, 0,5 L').mixedVariants, isTrue);
  });

  testWidgets('Angebote-Tab: gemerktes Produkt mit Angebot, neu markiert, entfernen', (tester) async {
    final api = FakeOfferApi()
      ..watchList.add(OfferWatch(
          id: 'w1', brand: 'Monster Energy', product: 'Energy Drink', zip: '55411', seenAt: DateTime(2026, 11, 26)))
      ..watchList.add(OfferWatch(id: 'w2', brand: 'Red Bull', product: 'Energy Drink', zip: '55411', seenAt: now))
      ..hitList = [
        hit(1, 'REWE', 99, desc: 'versch. Sorten', found: DateTime(2026, 11, 27, 6)),
        hit(2, 'EDEKA', 99),
      ];
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: OfferAlertSection(api: api, now: () => now)))));
    await tester.pumpAndSettle();
    expect(find.text('Monster Energy · Energy Drink'), findsOneWidget);
    expect(find.text('0,99 € bei REWE und EDEKA · bis Sa 28.11.'), findsOneWidget);
    expect(find.text('neu'), findsOneWidget);
    expect(find.textContaining('Verschiedene Sorten'), findsOneWidget);
    expect(find.text('Gerade kein Angebot in 55411'), findsOneWidget, reason: 'Red Bull');
    expect(api.calls, contains('seen'));

    await tester.tap(find.byTooltip('Nicht mehr melden').last);
    await tester.pumpAndSettle();
    expect(api.calls, contains('remove w2'));
    expect(find.text('Red Bull · Energy Drink'), findsNothing);
  });

  test('Preisverlauf: Tiefstpreis davor, "so günstig wie lange nicht" erst ab 4 Wochen Daten', () {
    final old1 = hit(10, 'Penny', 89, from: DateTime(2026, 9, 1), to: DateTime(2026, 9, 6));
    final old2 = hit(11, 'REWE', 109, from: DateTime(2026, 10, 6), to: DateTime(2026, 10, 11));
    final cur = hit(1, 'REWE', 99);
    final t = PriceTrend.of([old1, old2, cur], [cur], now);
    expect(t.previousLow?.priceCents, 89);
    expect(t.previousLow?.chainLabel, 'Penny');
    expect(t.weeks(now), greaterThanOrEqualTo(12));
    expect(t.isBestFor(now), isFalse, reason: '0,99 € ist teurer als 0,89 € im September');

    final cheaper = hit(2, 'EDEKA', 79);
    expect(PriceTrend.of([old1, old2, cheaper], [cheaper], now).isBestFor(now), isTrue);

    final young = hit(12, 'REWE', 129, from: DateTime(2026, 11, 15), to: DateTime(2026, 11, 21));
    expect(PriceTrend.of([young, cheaper], [cheaper], now).isBestFor(now), isFalse, reason: 'zu wenig Verlauf');
    expect(PriceTrend.of(const [], [cheaper], now).previousLow, isNull);
  });

  testWidgets('Angebote-Tab: Preisverlauf zeigt Tiefstpreis oder "so günstig wie lange nicht"', (tester) async {
    final api = FakeOfferApi()
      ..watchList.add(OfferWatch(id: 'w1', brand: 'Monster Energy', product: 'Energy Drink', zip: '55411', seenAt: now))
      ..watchList.add(OfferWatch(id: 'w2', brand: 'Red Bull', product: 'Energy Drink', zip: '55411', seenAt: now))
      ..hitList = [hit(1, 'REWE', 99), hit(3, 'Kaufland', 99, brand: 'Red Bull')]
      ..historyList = [
        hit(10, 'Penny', 89, from: DateTime(2026, 9, 1), to: DateTime(2026, 9, 6)),
        hit(1, 'REWE', 99),
        hit(20, 'REWE', 129, brand: 'Red Bull', from: DateTime(2026, 8, 3), to: DateTime(2026, 8, 8)),
        hit(3, 'Kaufland', 99, brand: 'Red Bull'),
      ];
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: OfferAlertSection(api: api, now: () => now)))));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('offer_low_w1')), findsOneWidget);
    expect(find.text('Tiefstpreis bisher: 0,89 € bei Penny (1.9.26)'), findsOneWidget);
    expect(find.byKey(const Key('offer_best_w2')), findsOneWidget);
    expect(find.textContaining('So günstig wie seit'), findsOneWidget);
  });

  testWidgets('Merken: suchen, Treffer antippen; ohne Angebot die Marke als Ganzes', (tester) async {
    final api = FakeOfferApi()
      ..groups = [
        OfferGroup(brand: 'Monster Energy', product: 'Energy Drink', offers: [hit(1, 'REWE', 99, desc: 'versch. Sorten')]),
        OfferGroup(brand: 'Ferrero', product: 'Mon Chéri', offers: [hit(2, 'EDEKA', 329)]),
      ];
    await tester.pumpWidget(MaterialApp(home: OfferWatchSearchScreen(api: api, initialQuery: 'monster')));
    await tester.tap(find.byKey(const Key('offer_search')));
    await tester.pumpAndSettle();
    expect(find.text('Bitte deine PLZ eingeben (5 Ziffern).'), findsOneWidget);
    expect(api.calls, isEmpty);

    await tester.enterText(find.byKey(const Key('offer_zip')), '55411');
    await tester.tap(find.byKey(const Key('offer_search')));
    await tester.pumpAndSettle();
    expect(api.calls, ['search monster 55411']);
    expect(api.zip, '55411', reason: 'PLZ gemerkt');
    expect(find.text('Ferrero · Mon Chéri'), findsOneWidget);
    await tester.tap(find.text('Monster Energy · Energy Drink'));
    await tester.pumpAndSettle();
    expect(api.calls.last, 'add Monster Energy|Energy Drink|55411');

    // Nichts im Angebot: Marke als Ganzes merken
    final api2 = FakeOfferApi()..zip = '55411';
    await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: OfferWatchSearchScreen(api: api2, initialQuery: 'monster white')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('offer_search')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Gerade kein Angebot zu „monster white“'), findsOneWidget);
    await tester.tap(find.byKey(const Key('offer_watch_any')));
    await tester.pumpAndSettle();
    expect(api2.calls.last, 'add monster white|*|55411');
  });

  test('Fehler der Funktion auf Deutsch', () {
    expect(describeOfferError(429, ''), contains('Zu viele Suchen'));
    expect(describeOfferError(404, ''), contains('noch nicht eingerichtet'));
  });
}
