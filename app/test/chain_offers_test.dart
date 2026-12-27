// Kettenangebote (PrijsProfeet): Zeilen lesen, Filter, Anzeige im
// Angebote-Tab mit Pflicht-Link, ohne Konto/Daten unsichtbar.

import 'package:einkaufs_optimierer/core/services/chain_offer_service.dart';
import 'package:einkaufs_optimierer/features/offer_alert/chain_offers_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final now = DateTime(2026, 12, 18, 10); // Freitag

Map<String, dynamic> row(String id, {String retailer = 'aldi_sued', String name = 'Pizza', int? cents = 399, String from = '2026-12-14', String until = '2026-12-20', String? brand}) => {
      'id': id,
      'retailer': retailer,
      'name': name,
      'brand': brand,
      'quantity': '400 g',
      'price_cents': cents,
      'original_price_cents': cents == null ? null : cents + 50,
      'unit_price_cents': 998,
      'unit': 'kg',
      'valid_from': from,
      'valid_until': until,
      'product_url': 'https://www.aldi-sued.de/produkt/x',
    };

ChainOffer offer(String id, {String retailer = 'aldi_sued', String name = 'Pizza', int? cents = 399, String from = '2026-12-14', String until = '2026-12-20', String? brand}) =>
    ChainOffer.fromJson(row(id, retailer: retailer, name: name, cents: cents, from: from, until: until, brand: brand))!;

class FakeChainApi extends ChainOfferApi {
  final bool on;
  final List<ChainOffer> offers;
  final List<ChainOffer> leaflets;
  const FakeChainApi(this.offers, {this.on = true, this.leaflets = const []});
  @override
  Future<List<ChainOffer>> loadLeaflets() async => leaflets;
  @override
  bool get available => on;
  @override
  Future<List<ChainOffer>> load({List<String>? retailers}) async =>
      retailers == null ? offers : offers.where((o) => retailers.contains(o.retailer)).toList();
}

Future<void> pump(WidgetTester t, ChainOfferApi api) async {
  await t.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: ChainOffersSection(api: api, now: () => now)))));
  await t.pumpAndSettle();
}

void main() {
  test('fromJson: Pflichtfelder, nur https-Links', () {
    expect(ChainOffer.fromJson({'id': 'x', 'retailer': 'aldi_sued'}), isNull);
    final o = ChainOffer.fromJson({...row('a'), 'product_url': 'javascript:alert(1)'})!;
    expect(o.productUrl, isNull);
    expect(o.priceCents, 399);
    expect(o.validUntil, DateTime(2026, 12, 20));
    expect(o.retailerLabel, 'ALDI SÜD');
    expect(chainOfferRetailerLabel('netto_de'), 'Netto (Nord)');
  });

  test('sichtbar: abgelaufene raus, laufende vor kommenden, dann nach Preis; Kette und Suche', () {
    final all = [
      offer('teuer', cents: 599),
      offer('billig', cents: 99, name: 'Milch'),
      offer('bald', cents: 49, from: '2026-12-21', until: '2026-12-27'),
      offer('vorbei', cents: 10, until: '2026-12-17'),
      offer('nord', retailer: 'aldi_nord', cents: 199, brand: 'Kaffeeland', name: 'Bohnen'),
    ];
    expect(visibleChainOffers(all, now).map((o) => o.id), ['billig', 'nord', 'teuer', 'bald']);
    expect(visibleChainOffers(all, now, retailer: 'aldi_nord').map((o) => o.id), ['nord']);
    expect(visibleChainOffers(all, now, query: 'kaffee').map((o) => o.id), ['nord'], reason: 'Marke zählt mit');
    expect(chainOfferValidity(all[2], now), 'ab Mo 21.12.');
    expect(chainOfferValidity(all[0], now), 'bis So 20.12.');
  });

  testWidgets('ohne Konto oder ohne Daten: nichts zu sehen', (t) async {
    await pump(t, FakeChainApi([offer('a')], on: false));
    expect(find.text('Prospekte'), findsNothing);
    await pump(t, const FakeChainApi([]));
    expect(find.text('Prospekte'), findsNothing);
  });

  testWidgets('mit Daten: Liste, Preis, Pflicht-Link, Kettenfilter und Suche', (t) async {
    await pump(t, FakeChainApi([
      offer('a', name: 'Pizza Margherita', cents: 199),
      offer('b', retailer: 'penny', name: 'Kaffee', cents: 499),
    ]));
    expect(find.text('Prospekte'), findsOneWidget);
    expect(find.byKey(const Key('chain_offers_attribution')), findsOneWidget);
    expect(find.textContaining('PrijsProfeet'), findsOneWidget);
    expect(find.text('1,99 €'), findsOneWidget);
    expect(find.text('2,49 €'), findsOneWidget, reason: 'Streichpreis');

    await t.tap(find.byKey(const Key('chain_chip_penny')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('chain_offer_a')), findsNothing);
    expect(find.byKey(const Key('chain_offer_b')), findsOneWidget);

    await t.tap(find.text('Alle'));
    await t.enterText(find.byKey(const Key('chain_offers_search')), 'pizza');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('chain_offer_a')), findsOneWidget);
    expect(find.byKey(const Key('chain_offer_b')), findsNothing);
  });

  Map<String, dynamic> lidl(int id, {String retailer = 'lidl', String name = 'Butter', int? cents = 139, int? app, String? until = '2026-12-19'}) => {
        'id': id,
        'retailer': retailer,
        'name': name,
        'price_cents': cents,
        'original_price_cents': 299,
        'app_price_cents': app,
        'unit_price_text': '1 kg = 5.56',
        'valid_from': '2026-12-14',
        'valid_until': until,
      };

  test('fromLeaflet: Pflichtfelder, eigene Quelle, sortiert auch nach App-Preis', () {
    expect(ChainOffer.fromLeaflet(lidl(1, cents: null)), isNull);
    expect(ChainOffer.fromLeaflet(lidl(1, until: null)), isNull);
    final o = ChainOffer.fromLeaflet(lidl(7, cents: null, app: 88))!;
    expect(o.id, 'prospekt-7');
    expect(o.source, ChainOfferSource.leaflet);
    expect(o.retailerLabel, 'Lidl');
    expect(visibleChainOffers([offer('a', cents: 99), o], now).first.id, 'prospekt-7');
  });

  testWidgets('Lidl: eigene Quellenangabe, App-Preis getrennt, kein PrijsProfeet', (t) async {
    await pump(t, FakeChainApi(const [], leaflets: [
      ChainOffer.fromLeaflet(lidl(1, app: 119))!,
      ChainOffer.fromLeaflet(lidl(2, name: 'Kefir', cents: null, app: 88))!,
    ]));
    expect(find.textContaining('PrijsProfeet'), findsNothing);
    expect(find.byKey(const Key('leaflet_offers_attribution')), findsOneWidget);
    expect(find.text('1,39 €'), findsOneWidget);
    expect(find.text('1,19 € mit App'), findsOneWidget);
    expect(find.text('0,88 € mit App'), findsOneWidget);
    expect(find.textContaining('1 kg = 5.56'), findsNWidgets(2));
  });

  testWidgets('beide Quellen: beide Angaben und Kettenfilter Lidl', (t) async {
    await pump(t, FakeChainApi([offer('a')], leaflets: [ChainOffer.fromLeaflet(lidl(1))!]));
    expect(find.byKey(const Key('chain_offers_attribution')), findsOneWidget);
    expect(find.byKey(const Key('leaflet_offers_attribution')), findsOneWidget);
    await t.tap(find.byKey(const Key('chain_chip_lidl')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('chain_offer_a')), findsNothing);
    expect(find.byKey(const Key('chain_offer_prospekt-1')), findsOneWidget);
  });

  test('gelesene Ketten verlinken auf ihre Prospektseite', () {
    final o = ChainOffer.fromLeaflet(lidl(1, retailer: 'aldi_nord'))!;
    expect(o.retailerLabel, 'ALDI Nord');
    expect(o.productUrl, 'https://www.aldi-nord.de/prospekte.html');
    expect(ChainOffer.fromLeaflet(lidl(2, retailer: 'rewe'))!.productUrl, isNull);
  });

  testWidgets('mehrere gelesene Ketten; was PrijsProfeet liefert, steht nicht doppelt da', (t) async {
    await pump(t, FakeChainApi([offer('a')], leaflets: [
      ChainOffer.fromLeaflet(lidl(1))!,
      ChainOffer.fromLeaflet(lidl(2, retailer: 'kaufland'))!,
      ChainOffer.fromLeaflet(lidl(3, retailer: 'aldi_sued'))!,
    ]));
    expect(find.textContaining('Kaufland, Lidl: automatisch'), findsOneWidget);
    expect(find.byKey(const Key('chain_offer_prospekt-2')), findsOneWidget);
    expect(find.byKey(const Key('chain_offer_prospekt-3')), findsNothing);
  });

  testWidgets('viele Angebote: erst 20, dann mehr', (t) async {
    await pump(t, FakeChainApi([for (var i = 0; i < 30; i++) offer('o$i', cents: 100 + i)]));
    expect(find.textContaining('Mehr zeigen (10 weitere)'), findsOneWidget);
    expect(find.byKey(const Key('chain_offer_o25')), findsNothing);
    await t.ensureVisible(find.textContaining('Mehr zeigen'));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Mehr zeigen'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('chain_offer_o25')), findsOneWidget);
  });
}
