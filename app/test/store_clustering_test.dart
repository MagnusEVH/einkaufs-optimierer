import 'package:einkaufs_optimierer/core/models/store.dart';
import 'package:einkaufs_optimierer/core/services/store_directory.dart';
import 'package:einkaufs_optimierer/features/stores_map/store_clustering.dart';
import 'package:einkaufs_optimierer/features/stores_map/store_filters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

Store _s(String id, double lat, double lon) =>
    Store(id: id, chain: SupermarketChain.rewe, name: id, address: '', latitude: lat, longitude: lon);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await StoreDirectory.load();
  });

  List<Store> all() => StoreDirectory.all;

  void expectEachStoreOnce(List<Store> stores, List<StoreCluster> clusters) {
    final ids = [for (final c in clusters) for (final s in c.stores) s.id];
    expect(ids, hasLength(stores.length));
    expect(ids.toSet(), {for (final s in stores) s.id});
  }

  test('Jeder Laden steckt auf jeder Zoomstufe in genau einer Gruppe', () {
    for (var z = 5; z <= 18; z++) {
      expectEachStoreOnce(all(), clusterStores(all(), z));
    }
  });

  test('Nah dran (ab Straßenebene) steht jeder Laden einzeln', () {
    for (final z in [clusterUntilZoom, 17, 18]) {
      final c = clusterStores(all(), z);
      expect(c, hasLength(all().length), reason: 'Zoom $z');
      expect(c.every((x) => x.isSingle), isTrue);
    }
  });

  test('Herausgezoomt wird stark zusammengefasst', () {
    final n = all().length;
    final z7 = clusterStores(all(), 7);
    expect(z7.length, lessThan(n ~/ 10), reason: 'Zoom 7: ${z7.length} Marker für $n Läden');
    expect(z7.where((c) => !c.isSingle), isNotEmpty);
  });

  test('Je weiter hinein, desto mehr Marker (nie weniger)', () {
    var prev = 0;
    for (var z = 5; z <= clusterUntilZoom; z++) {
      final count = clusterStores(all(), z).length;
      expect(count, greaterThanOrEqualTo(prev), reason: 'Zoom $z: $count < $prev');
      prev = count;
    }
  });

  test('Marker überdecken sich nicht: Gruppenzentren mindestens einen halben Radius auseinander', () {
    for (var z = 6; z < clusterUntilZoom; z++) {
      final c = clusterStores(all(), z);
      var closest = double.infinity;
      for (var i = 0; i < c.length; i++) {
        for (var j = i + 1; j < c.length; j++) {
          final a = c[i].center, b = c[j].center;
          // Grobfilter: weiter als ~2 Radien in Breitengraden → überspringen
          if ((a.latitude - b.latitude).abs() > 0.02 * (1 << (16 - z))) continue;
          final d = pixelDistance(a, b, z);
          if (d < closest) closest = d;
        }
      }
      expect(closest, greaterThanOrEqualTo(clusterRadiusPx / 2), reason: 'Zoom $z: nur $closest px');
    }
  });

  test('Eine Gruppe fasst nur Nahes zusammen: jeder Laden höchstens 2 Radien vom Gruppenzentrum', () {
    for (var z = 5; z < clusterUntilZoom; z++) {
      var worst = 0.0;
      for (final c in clusterStores(all(), z)) {
        for (final s in c.stores) {
          final d = pixelDistance(c.center, LatLng(s.latitude, s.longitude), z);
          if (d > worst) worst = d;
        }
      }
      expect(worst, lessThanOrEqualTo(2 * clusterRadiusPx), reason: 'Zoom $z: $worst px');
    }
  });

  test('Zwei Läden 100 m auseinander: bei Zoom 14 eine Gruppe, bei Zoom 17 zwei Marker', () {
    final two = [_s('a', 54.0950, 13.3800), _s('b', 54.0959, 13.3800)]; // ~100 m, Greifswald
    expect(clusterStores(two, 14), hasLength(1));
    expect(clusterStores(two, 14).single.count, 2);
    expect(clusterStores(two, 17), hasLength(2));
  });

  test('Gruppenzentrum ist der Schwerpunkt', () {
    final two = [_s('a', 50.0, 7.0), _s('b', 50.0, 7.001)];
    final c = clusterStores(two, 10).single;
    expect(c.center.latitude, closeTo(50.0, 1e-6));
    expect(c.center.longitude, closeTo(7.0005, 1e-6));
  });

  test('Gefilterte Liste (nur Asia & International) wird ebenso vollständig gruppiert', () {
    final special = filterStores(all(), district: 'Alle', chainFilter: 'Asia & International');
    for (final z in [7, 12, 16]) {
      expectEachStoreOnce(special, clusterStores(special, z));
    }
  });
}
