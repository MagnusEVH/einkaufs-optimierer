import 'package:einkaufs_optimierer/core/models/store.dart';
import 'package:einkaufs_optimierer/core/services/store_directory.dart';
import 'package:einkaufs_optimierer/features/stores_map/store_filters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await StoreDirectory.load();
  });

  List<Store> all() => StoreDirectory.all;
  List<Store> f({String district = 'Alle', String chain = 'Alle'}) =>
      filterStores(all(), district: district, chainFilter: chain);

  const rlp = 'Rheinland-Pfalz', mv = 'Mecklenburg-Vorpommern', vg = 'Vorpommern-Greifswald';

  test('Ladenliste RLP ist geladen und plausibel', () {
    final r = all().where((s) => s.region == rlp).toList();
    expect(r.length, greaterThan(1500), reason: 'ganz RLP aus OSM');
    expect(StoreDirectory.districtsByRegion[rlp]!.length, greaterThanOrEqualTo(30), reason: '24 Kreise + 12 kreisfreie Städte');
    // Alle Koordinaten liegen in RLP (grober Rahmen)
    for (final s in r) {
      expect(s.latitude, inInclusiveRange(48.9, 51.0), reason: s.id);
      expect(s.longitude, inInclusiveRange(6.0, 8.6), reason: s.id);
    }
  });

  test('Landkreis Vorpommern-Greifswald ist da, mit Asia-Läden und ALDI Nord', () {
    expect(StoreDirectory.districtsByRegion[mv], [vg]);
    final r = f(district: vg);
    expect(r.length, greaterThan(80));
    expect(r.every((s) => s.region == mv), isTrue);
    // Grober Rahmen: Usedom bis Pasewalk/Anklam
    for (final s in r) {
      expect(s.latitude, inInclusiveRange(53.3, 54.3), reason: s.id);
      expect(s.longitude, inInclusiveRange(12.9, 14.5), reason: s.id);
    }
    expect(f(district: vg, chain: 'Asia & International').where((s) => s.chain == SupermarketChain.asia), isNotEmpty);
    expect(r.where((s) => s.chain == SupermarketChain.aldi_nord), isNotEmpty);
    expect(r.where((s) => s.chain == SupermarketChain.aldi_sued), isEmpty);
  });

  test('Ganzes Bundesland wählbar: RLP + MV ergeben alle Läden', () {
    final a = f(district: regionArea(rlp)), b = f(district: regionArea(mv));
    expect(a.every((s) => s.region == rlp), isTrue);
    expect(a.length + b.length, all().length);
    expect(a.where((s) => s.district == vg), isEmpty);
  });

  test('Alle/Alle liefert den kompletten Datensatz', () {
    expect(f(), hasLength(all().length));
  });

  test('Landkreis-Filter liefert nur Läden dieses Landkreises', () {
    for (final d in ['Mainz-Bingen', 'Rhein-Hunsrück-Kreis', 'Mainz']) {
      final r = f(district: d);
      expect(r, isNotEmpty, reason: d);
      expect(r.every((s) => s.district == d), isTrue);
    }
    final sum = StoreDirectory.districts.map((d) => f(district: d).length).fold<int>(0, (a, b) => a + b);
    expect(sum, all().where((s) => s.district != null).length);
  });

  test('Kategorien filtern nach Ladentyp', () {
    expect(f(chain: 'Discounter').every((s) => s.chain.isDiscounter), isTrue);
    expect(f(chain: 'Supermarkt').every((s) => s.chain.isSupermarket), isTrue);
    expect(f(chain: 'Drogerie').every((s) => s.chain.isDrugstore), isTrue);
    expect(f(chain: 'Mit Preisen').every((s) => s.chain.hasPrices), isTrue);
    final special = f(chain: 'Asia & International');
    expect(special.where((s) => s.chain == SupermarketChain.asia), isNotEmpty);
    expect(special.where((s) => s.chain == SupermarketChain.international), isNotEmpty);
    expect(f(chain: 'Bio'), isNotEmpty);
  });

  test('Cluster-Filter liefert nur Läden mit Cluster', () {
    final r = f(chain: 'Mehrere an einem Ort');
    expect(r, isNotEmpty);
    expect(r.every((s) => s.clusterNum != null), isTrue);
  });

  test('Landkreis und Kategorie werden kombiniert', () {
    final r = f(district: 'Rhein-Hunsrück-Kreis', chain: 'Drogerie');
    expect(r, isNotEmpty);
    expect(r.every((s) => s.district == 'Rhein-Hunsrück-Kreis' && s.chain.isDrugstore), isTrue);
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
