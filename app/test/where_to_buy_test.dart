import 'package:einkaufs_optimierer/core/models/store.dart';
import 'package:einkaufs_optimierer/core/services/location_service.dart';
import 'package:einkaufs_optimierer/core/services/store_directory.dart';
import 'package:einkaufs_optimierer/core/services/where_to_buy.dart';
import 'package:einkaufs_optimierer/features/stores_map/where_to_buy_screen.dart';
import 'package:einkaufs_optimierer/features/stores_map/widgets/report_sheet.dart';
import 'package:einkaufs_optimierer/features/stores_map/widgets/store_reports_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Store _s(String id, SupermarketChain c, String name, double lat, double lon) =>
    Store(id: id, chain: c, name: name, address: '', latitude: lat, longitude: lon);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Bingen 49.965/7.895; ~0,009° Breite ≈ 1 km
  const here = UserLocation(latitude: 49.965, longitude: 7.895);
  final now = DateTime(2026, 11, 29, 12);
  final asiaNear = _s('a1', SupermarketChain.asia, 'Asia Markt', 49.974, 7.895); // ~1 km
  final asiaFar = _s('a2', SupermarketChain.asia, 'Asia Shop', 50.010, 7.895); // ~5 km
  final asiaVeryFar = _s('a3', SupermarketChain.asia, 'Asia Greifswald', 54.09, 13.38); // > 50 km
  final polski = _s('i1', SupermarketChain.international, 'Polski Sklep', 50.020, 7.895); // ~6 km
  final orient = _s('i2', SupermarketChain.international, 'Orient Market', 49.970, 7.895); // ~0,5 km
  final rewe = _s('r1', SupermarketChain.rewe, 'REWE', 49.966, 7.895);
  final stores = [asiaNear, asiaFar, asiaVeryFar, polski, orient, rewe];

  ProductReport rep(String id, int daysAgo) => ProductReport(
      storeId: id, product: 'Kimchi', reports: 1, lastReported: now.subtract(Duration(days: daysAgo)), lastPriceCents: 349);

  List<WhereResult> rank(String q, {List<ProductReport> reports = const [], bool byRoute = false, UserLocation? home, UserLocation? work}) =>
      rankWhereToBuy(query: q, stores: stores, reports: reports, from: here, now: now, byRoute: byRoute, home: home, work: work);

  test('Kimchi ohne Meldungen: Asia-Läden nach Entfernung, nichts über 50 km, keine anderen Läden', () {
    final r = rank('Kimchi');
    expect(r.map((e) => e.store.id), ['a1', 'a2']);
    expect(r.every((e) => e.kind == WhereKind.likely), isTrue);
  });

  test('Gemeldet steht vor vermutet, auch wenn weiter weg', () {
    final r = rank('Kimchi', reports: [rep('r1', 1), rep('a2', 3)]);
    expect(r.map((e) => '${e.store.id}:${e.kind.name}'), ['r1:reported', 'a2:reported', 'a1:likely']);
    expect(r.first.report!.lastPriceCents, 349);
  });

  test('Meldung älter als 180 Tage fällt weg, ab 60 Tagen verblasst', () {
    final r = rank('Kimchi', reports: [rep('r1', 200), rep('a2', 90)]);
    expect(r.where((e) => e.kind == WhereKind.reported).map((e) => e.store.id), ['a2']);
    expect(r.first.report!.isFaded(now), isTrue);
    expect(rep('a2', 10).isFaded(now), isFalse);
  });

  test('Meldung für einen Laden über 50 km fällt weg', () {
    expect(rank('Kimchi', reports: [rep('a3', 1)]).where((e) => e.kind == WhereKind.reported), isEmpty);
  });

  test('Osteuropäisch: passender Name (Polski Sklep) vor anderem internationalen Laden, obwohl weiter weg', () {
    final r = rank('Pelmeni');
    expect(r.map((e) => '${e.store.id}:${e.kind.name}'), ['i1:likely', 'i2:maybe']);
  });

  test('Arbeitsroute: sortiert nach Umweg statt nach Entfernung', () {
    // Zuhause im Süden, Arbeit im Norden: a2 (5 km nördlich) liegt fast auf dem Weg
    const home = UserLocation(latitude: 49.960, longitude: 7.895);
    const work = UserLocation(latitude: 50.030, longitude: 7.895);
    final r = rank('Kimchi', byRoute: true, home: home, work: work);
    expect(r.map((e) => e.store.id).toSet(), {'a1', 'a2'});
    expect(r.every((e) => e.detourMeters! < 100), isTrue, reason: 'beide liegen auf der Linie');
    // Laden abseits der Route
    final off = _s('a9', SupermarketChain.asia, 'Asia Seite', 49.995, 7.995); // ~7 km östlich der Route
    final r2 = rankWhereToBuy(query: 'Kimchi', stores: [off, asiaFar], reports: const [], from: here, now: now, byRoute: true, home: home, work: work);
    expect(r2.map((e) => e.store.id), ['a2', 'a9']);
    expect(r2.last.detourMeters, greaterThan(5000));
  });

  test('Ohne Zuhause/Arbeit wird trotz byRoute nach Entfernung sortiert', () {
    final r = rank('Kimchi', byRoute: true);
    expect(r.first.detourMeters, isNull);
    expect(r.map((e) => e.store.id), ['a1', 'a2']);
  });

  test('Alltagsartikel ohne Meldung: keine Vermutung', () {
    expect(rank('Milch'), isEmpty);
  });

  test('Echte Ladenliste: Kimchi in Greifswald findet den Asia-Laden dort', () async {
    await StoreDirectory.load();
    await StoreDirectory.ensureAround(54.0935, 13.3870, 30);
    final r = rankWhereToBuy(
        query: 'Kimchi', stores: StoreDirectory.all, reports: const [], from: const UserLocation(latitude: 54.0935, longitude: 13.3870), now: now);
    expect(r, isNotEmpty);
    expect(r.first.store.city, 'Greifswald');
    expect(r.every((e) => e.store.chain == SupermarketChain.asia), isTrue);
  });

  test('Anzeige: Entfernung und Alter', () {
    expect(formatMeters(450), '450 m');
    expect(formatMeters(2345), '2,3 km');
    expect(formatMeters(23456), '23 km');
    expect(formatAgo(now, now), 'heute');
    expect(formatAgo(now.subtract(const Duration(days: 1)), now), 'gestern');
    expect(formatAgo(now.subtract(const Duration(days: 5)), now), 'vor 5 Tagen');
    expect(formatAgo(now.subtract(const Duration(days: 21)), now), 'vor 3 Wochen');
    expect(formatAgo(now.subtract(const Duration(days: 90)), now), 'vor 3 Monaten');
  });

  testWidgets('Bildschirm ohne Konto: Kimchi in Greifswald zeigt den Asia-Laden als „vermutlich“', (tester) async {
    await tester.runAsync(() async {
      await StoreDirectory.load();
      await StoreDirectory.ensureAround(54.0935, 13.3870, 30);
    });
    Store? picked;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (ctx) => TextButton(
          onPressed: () async => picked = await Navigator.push<Store>(ctx, MaterialPageRoute(
            builder: (_) => const WhereToBuyScreen(from: UserLocation(latitude: 54.0935, longitude: 13.3870), initialQuery: 'kimchi'),
          )),
          child: const Text('los'),
        ),
      ),
    ));
    await tester.tap(find.text('los'));
    await tester.pumpAndSettle();
    expect(find.text('VERMUTLICH'), findsOneWidget);
    expect(find.text('Asia Laden'), findsOneWidget);
    expect(find.textContaining('mit Konto'), findsOneWidget, reason: 'Hinweis: Meldungen nur mit Konto');
    await tester.tap(find.text('Asia Laden'));
    await tester.pumpAndSettle();
    expect(picked?.name, 'Asia Laden', reason: 'Antippen gibt den Laden an die Karte zurück');
  });

  testWidgets('Laden-Detail ohne Konto: Knopf „Gibt\'s hier melden“ erklärt die Anmeldung', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: StoreReportsSection(store: asiaNear))));
    await tester.tap(find.text("Gibt's hier melden"));
    await tester.pumpAndSettle();
    expect(find.textContaining('nur mit Konto'), findsOneWidget);
  });

  test('Preis beim Melden', () {
    expect(parsePriceCents(''), isNull);
    expect(parsePriceCents('3,49'), 349);
    expect(parsePriceCents('3.49 €'), 349);
    expect(parsePriceCents('3'), 300);
    expect(parsePriceCents('0'), -1);
    expect(parsePriceCents('abc'), -1);
    expect(parsePriceCents('1500'), -1);
  });

  test('Fehlertexte', () {
    expect(describeReportError('too many reports', 'P0001'), contains('30 Meldungen'));
    expect(describeReportError('x', '42501'), contains('anmelden'));
    expect(describeReportError('Could not find the function', 'PGRST202'), contains('noch nicht eingerichtet'));
  });
}
