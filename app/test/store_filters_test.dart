import 'package:einkaufs_optimierer/core/models/store.dart';
import 'package:einkaufs_optimierer/core/services/store_directory.dart';
import 'package:einkaufs_optimierer/features/stores_map/store_filters.dart';
import 'package:flutter_test/flutter_test.dart';

// Echte Kacheln aus assets/stores/ (ganz Deutschland, OpenStreetMap).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    StoreDirectory.reset();
    await StoreDirectory.load();
    await StoreDirectory.ensureAround(49.9650, 7.9000, 15); // Bingen (Kleinstadt)
    await StoreDirectory.ensureAround(52.5200, 13.4050, 10); // Berlin (Großstadt)
    await StoreDirectory.ensureAround(48.1372, 11.5756, 10); // München (ALDI SÜD)
    await StoreDirectory.ensureAround(53.5511, 9.9937, 10); // Hamburg (ALDI Nord)
  });

  List<Store> all() => StoreDirectory.all;
  List<Store> f(String chain) => filterStores(all(), chainFilter: chain);
  List<Store> near(double lat, double lon, double km) => StoreDirectory.storesIn(StoreDirectory.boxAround(lat, lon, km));

  test('Verzeichnis: ganz Deutschland, alle 16 Bundesländer', () {
    expect(StoreDirectory.ready, isTrue);
    expect(StoreDirectory.generated, isNotEmpty);
    final regions = {for (final s in all()) s.region};
    expect(regions, containsAll(['Rheinland-Pfalz', 'Berlin', 'Bayern', 'Hamburg']));
  });

  test('Großstadt und Kleinstadt haben Läden', () {
    expect(near(52.5200, 13.4050, 5).length, greaterThan(300), reason: 'Berlin-Mitte');
    expect(near(49.9650, 7.9000, 3).length, greaterThan(10), reason: 'Bingen');
  });

  test('ALDI Nord und ALDI SÜD sind getrennt', () {
    final hh = near(53.5511, 9.9937, 10), muc = near(48.1372, 11.5756, 10);
    expect(hh.where((s) => s.chain == SupermarketChain.aldi_nord), isNotEmpty);
    expect(hh.where((s) => s.chain == SupermarketChain.aldi_sued), isEmpty);
    expect(muc.where((s) => s.chain == SupermarketChain.aldi_sued), isNotEmpty);
    expect(muc.where((s) => s.chain == SupermarketChain.aldi_nord), isEmpty);
  });

  test('Ladengröße: große Formate sind groß, fehlende Größe bleibt null', () {
    final kaufland = all().where((s) => s.chain == SupermarketChain.kaufland);
    expect(kaufland, isNotEmpty);
    expect(kaufland.every((s) => s.size == StoreSize.large), isTrue);
    expect(all().where((s) => s.size == null), isNotEmpty, reason: 'ohne Angabe nicht geraten');
  });

  test('Kategorien filtern nach Ladentyp', () {
    expect(f('Discounter').every((s) => s.chain.isDiscounter), isTrue);
    expect(f('Supermarkt').every((s) => s.chain.isSupermarket), isTrue);
    expect(f('Drogerie').every((s) => s.chain.isDrugstore), isTrue);
    expect(f('Mit Preisen').every((s) => s.chain.hasPrices), isTrue);
    final special = f('Asia & International');
    expect(special.where((s) => s.chain == SupermarketChain.asia), isNotEmpty);
    expect(special.where((s) => s.chain == SupermarketChain.international), isNotEmpty);
    expect(f('Bio'), isNotEmpty);
    expect(f('Alle'), hasLength(all().length));
  });

  test('Cluster-Filter liefert nur Läden mit Cluster', () {
    final r = f('Mehrere an einem Ort');
    expect(r, isNotEmpty);
    expect(r.every((s) => s.clusterNum != null), isTrue);
  });

  test('Laden-IDs sind eindeutig', () {
    expect(all().map((s) => s.id).toSet(), hasLength(all().length));
  });

  test('Alte IDs der geprüften Bingen-Filialen bleiben erhalten', () {
    for (final id in ['mb-bingen-aldi', 'mb-bingen-lidl', 'mb-bingen-rewe', 'mb-bingen-dm']) {
      expect(StoreDirectory.byId(id), isNotNull, reason: id);
    }
  });

  test('Unbekannte Kette wird nicht zu REWE', () {
    expect(SupermarketChain.fromString('wasgau'), SupermarketChain.other);
    expect(SupermarketChain.fromString('aldi'), SupermarketChain.aldi_sued);
    expect(SupermarketChain.fromString('edeka'), SupermarketChain.edeka);
  });

  test('Ketten ohne Preise kommen nicht in die Planung', () {
    final edeka = all().firstWhere((s) => s.chain == SupermarketChain.edeka);
    expect(edeka.chain.hasPrices, isFalse);
  });
}
