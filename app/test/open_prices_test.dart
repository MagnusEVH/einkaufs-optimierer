// Offene Preise (Open Prices): Menge lesen, nur sichere Zuordnung zum
// Katalog, Median ohne Angebotspreise, Rangfolge im Optimierer.

import 'package:einkaufs_optimierer/core/models/store.dart';
import 'package:einkaufs_optimierer/core/services/catalog_service.dart';
import 'package:einkaufs_optimierer/core/services/community_price_service.dart';
import 'package:einkaufs_optimierer/core/services/open_price_service.dart';
import 'package:einkaufs_optimierer/core/services/optimizer_service.dart';
import 'package:flutter_test/flutter_test.dart';

final now = DateTime(2026, 12, 18, 12);
OpenPriceRow row(String? name, String? qty, int cents,
        {String? brand = 'Milbona', String chain = 'lidl', bool discounted = false, DateTime? day}) =>
    OpenPriceRow(
        name: name,
        brand: brand,
        quantity: qty,
        chain: chain,
        priceCents: cents,
        discounted: discounted,
        observedOn: day ?? DateTime(2026, 12, 17));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => CatalogService.loadCatalog());
  setUp(() {
    OpenPriceService.setForTest({});
    CommunityPriceService.setForTest({});
  });

  test('parseQuantity', () {
    expect(parseQuantity('500 g'), (amount: 500.0, base: 'g'));
    expect(parseQuantity('1 kg'), (amount: 1000.0, base: 'g'));
    expect(parseQuantity('1,5 l'), (amount: 1500.0, base: 'ml'));
    expect(parseQuantity('33 cl'), (amount: 330.0, base: 'ml'));
    expect(parseQuantity('6 x 1,5 l'), isNull,
        reason: 'Mehrfachpackung: unsicher');
    expect(parseQuantity(null), isNull);
  });

  test('sichere Zuordnung: Name, Bio und Größe müssen passen', () {
    expect(sureMatch(row('Skyr Natur', '500 g', 129))?.name, 'Skyr Natur 500g');
    expect(sureMatch(row('Skyr Natur', '500 g', 129, brand: null)), isNull,
        reason: 'ohne Marke: könnte teure Markenware sein');
    expect(sureMatch(row('Skyr Natur', '500 g', 199, brand: 'Arla')), isNull,
        reason: 'fremde Marke ist nicht die Eigenmarke');
    expect(sureMatch(row('Skyr Natur', '1 kg', 229)), isNull,
        reason: 'andere Größe');
    expect(sureMatch(row('Skyr Natur', null, 129)), isNull,
        reason: 'ohne Größe');
    expect(sureMatch(row('Kerrygold Irische Butter', '250 g', 249))?.name,
        'Kerrygold Irische Butter 250g');
    expect(sureMatch(row('Zartbitter Schokolade', '100 g', 99)), isNull,
        reason: 'Vollmilch ist nicht Zartbitter');
    expect(sureMatch(row('Pizza Mehl', '1000 g', 99)), isNull,
        reason: 'fremdes Wort');
    expect(sureMatch(row('Frische Vollmilch, 3,5 % Fett', '1000 ml', 99))?.name,
        'Frische Vollmilch 3,5% 1L',
        reason: 'Füllwörter zählen nicht');
    expect(
        sureMatch(row(
            'Fermentiertes Erzeugnis mit Ackerbohnenprotein', '400 g', 169)),
        isNull,
        reason: 'nicht im Katalog');
    expect(sureMatch(row(null, '500 g', 129)), isNull);
  });

  test('Eigenmarken der dänischen Kette Netto sind keine von Marken-Discount', () {
    for (final brand in ['frija', 'La Campagna']) {
      expect(sureMatch(row('Deutsche Markenbutter', '250 g', 105, brand: brand, chain: 'netto')), isNull, reason: brand);
    }
    expect(sureMatch(row('Deutsche Markenbutter', '250 g', 105, brand: 'Gutes Land', chain: 'netto')), isNotNull,
        reason: 'Eigenmarke von Marken-Discount zählt weiter');
  });

  test('Median je Produkt und Kette, ohne Angebote und ohne Altes', () {
    final skyr = sureMatch(row('Skyr Natur', '500 g', 1))!;
    final agg = aggregateOpenPrices([
      row('Skyr Natur', '500 g', 129),
      row('Skyr Natur', '500 g', 139),
      row('Skyr Natur', '500 g', 149),
      row('Skyr Natur', '500 g', 99, discounted: true),
      row('Skyr Natur', '500 g', 10, day: DateTime(2026, 5, 1)),
      row('Skyr Natur', '500 g', 159, chain: 'rewe'),
    ], now);
    expect(agg['${skyr.id}|lidl']?.medianCents, 139);
    expect(agg['${skyr.id}|lidl']?.samples, 3);
    expect(agg['${skyr.id}|rewe']?.medianCents, 159);
  });

  test('Median nur aus den 30 Tagen bis zur neuesten Meldung je Kette', () {
    final skyr = sureMatch(row('Skyr Natur', '500 g', 1))!;
    OpenPrice? lidl(List<OpenPriceRow> rows) => aggregateOpenPrices(rows, now)['${skyr.id}|lidl'];

    // Preis von Juli und Preis von November: der Mittelwert galt nie
    final mixed = [
      row('Skyr Natur', '500 g', 99, day: DateTime(2026, 7, 2)),
      row('Skyr Natur', '500 g', 79, day: DateTime(2026, 11, 30)),
    ];
    for (final rows in [mixed, mixed.reversed.toList()]) {
      expect(lidl(rows)?.medianCents, 79);
      expect(lidl(rows)?.samples, 1);
      expect(lidl(rows)?.lastSeen, DateTime(2026, 11, 30));
    }

    // Grenze wie auf dem Server: 29 Tage davor zählt, 30 nicht. Die Umstellung
    // auf Winterzeit (25.10.) darf keinen Tag verschieben.
    expect(
        lidl([
          row('Skyr Natur', '500 g', 100, day: DateTime(2026, 10, 12)),
          row('Skyr Natur', '500 g', 120, day: DateTime(2026, 11, 10)),
        ])?.medianCents,
        110);
    expect(
        lidl([
          row('Skyr Natur', '500 g', 100, day: DateTime(2026, 10, 11)),
          row('Skyr Natur', '500 g', 120, day: DateTime(2026, 11, 10)),
        ])?.medianCents,
        120);

    // Gibt es nur Älteres, zählt das Jüngste davon
    expect(lidl([row('Skyr Natur', '500 g', 99, day: DateTime(2026, 7, 2))])?.medianCents, 99);

    // Jede Kette hat ihre eigene neueste Meldung, Angebote verschieben sie nicht
    final chains = aggregateOpenPrices([
      row('Skyr Natur', '500 g', 99, day: DateTime(2026, 7, 2)),
      row('Skyr Natur', '500 g', 59, discounted: true),
      row('Skyr Natur', '500 g', 129, chain: 'rewe'),
    ], now);
    expect(chains['${skyr.id}|lidl']?.medianCents, 99);
    expect(chains['${skyr.id}|rewe']?.medianCents, 129);
  });

  test('Optimierer: Gemeinschaft vor Open Prices vor Katalog', () {
    final skyr = sureMatch(row('Skyr Natur', '500 g', 1))!;
    final catalog =
        OptimizerService.unitPrice(skyr, SupermarketChain.lidl, now);
    OpenPriceService.setForTest({'${skyr.id}|lidl': OpenPrice(111, 2, now)});
    expect(OptimizerService.unitPrice(skyr, SupermarketChain.lidl, now), 111,
        reason: 'statt Katalog $catalog');
    CommunityPriceService.setForTest(
        {'${skyr.id}|lidl': const CommunityPrice(105, 2, null)});
    expect(OptimizerService.unitPrice(skyr, SupermarketChain.lidl, now), 105);
  });
}
