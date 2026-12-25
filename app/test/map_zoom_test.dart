import 'package:einkaufs_optimierer/core/models/store.dart';
import 'package:einkaufs_optimierer/core/models/user_preferences.dart';
import 'package:einkaufs_optimierer/core/services/store_directory.dart';
import 'package:einkaufs_optimierer/features/stores_map/chain_style.dart';
import 'package:einkaufs_optimierer/features/stores_map/map_zoom.dart';
import 'package:einkaufs_optimierer/features/stores_map/widgets/store_markers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Store _s(String id, SupermarketChain chain, {StoreSize? size, double lat = 50.0, double lon = 8.0, String name = ''}) => Store(
      id: id,
      chain: chain,
      name: name.isEmpty ? chain.displayName : name,
      address: '',
      latitude: lat,
      longitude: lon,
      size: size,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final large = _s('l', SupermarketChain.kaufland, size: StoreSize.large);
  final medium = _s('m', SupermarketChain.rewe, size: StoreSize.medium);
  final unknown = _s('u', SupermarketChain.lidl); // ohne Größe = mittel
  final small = _s('s', SupermarketChain.asia, size: StoreSize.small, name: 'Asia Hoa Mai');
  final smallPreferred = _s('p', SupermarketChain.netto, size: StoreSize.small);
  final all = [small, medium, large, unknown, smallPreferred];

  Set<String> ids(List<Store> l) => {for (final s in l) s.id};

  group('Gestaffelte Anzeige', () {
    test('Zoomwerte stehen zentral und aufsteigend', () {
      expect(kMinStoreZoom, 11);
      expect(kPreferredAndLargeZoom, kMinStoreZoom);
      expect(kMediumZoom, 12);
      expect(kAllStoresZoom, 13);
    });

    test('Unter Stadtebene keine Läden', () {
      expect(visibleStoresAt(all, 10.9), isEmpty);
      expect(visibleStoresAt(all, 6), isEmpty);
    });

    test('Ohne Vorliebe zählt nur die Größe; fehlende Größe = mittel', () {
      expect(ids(visibleStoresAt(all, 11)), {'l'});
      expect(ids(visibleStoresAt(all, 12)), {'l', 'm', 'u'});
      expect(ids(visibleStoresAt(all, 13)), {'l', 'm', 'u', 's', 'p'});
    });

    test('Bevorzugte Kette erscheint schon ab 11, auch wenn klein', () {
      const pref = {'netto'};
      expect(ids(visibleStoresAt(all, 11, preferredChains: pref)), {'l', 'p'});
      expect(storeRank(smallPreferred, preferredChains: pref), greaterThan(storeRank(large, preferredChains: pref)));
    });

    test('Rauszoomen: umgekehrte Reihenfolge', () {
      final at13 = ids(visibleStoresAt(all, 13)), at12 = ids(visibleStoresAt(all, 12)), at11 = ids(visibleStoresAt(all, 11));
      expect(at13.containsAll(at12) && at12.containsAll(at11), isTrue);
      expect(at13.difference(at12), {'s', 'p'}, reason: 'kleine gehen zuerst');
      expect(at12.difference(at11), {'m', 'u'}, reason: 'dann mittlere');
    });

    test('Höhere Priorität liegt oben (wird zuletzt gezeichnet)', () {
      final drawn = visibleStoresAt(all, 13, preferredChains: const {'netto'});
      expect(drawn.last.id, 'p');
      expect(drawn.first.id, 's');
      final ranks = [for (final s in drawn) storeRank(s, preferredChains: const {'netto'})];
      expect(ranks, orderedEquals([...ranks]..sort()));
    });

    test('Voreinstellung der Ketten ist keine Vorliebe', () {
      expect(const UserPreferences().chosenChains, isEmpty);
      expect(const UserPreferences(preferredChains: ['lidl', 'rewe']).chosenChains, {'lidl', 'rewe'});
    });
  });

  group('Marker', () {
    test('ALDI Nord und ALDI SÜD unterscheiden sich in Name und Farbe', () {
      expect(chainMarkerNameFor(SupermarketChain.aldi_nord), 'ALDI Nord');
      expect(chainMarkerNameFor(SupermarketChain.aldi_sued), 'ALDI SÜD');
      expect(chainColorFor(SupermarketChain.aldi_nord), isNot(chainColorFor(SupermarketChain.aldi_sued)));
    });

    test('Lesbare Namen für REWE, Lidl; unbekannte Kette neutral mit eigenem Namen', () {
      expect(storeMarkerText(medium), 'REWE');
      expect(storeMarkerText(unknown), 'Lidl');
      final wasgau = _s('w', SupermarketChain.other, name: 'Wasgau');
      expect(storeMarkerText(wasgau), 'Wasgau');
      expect(storeMarkerText(_s('x', SupermarketChain.other, name: ' ')), 'Markt');
      expect(chainColorFor(SupermarketChain.other), const Color(0xFF6B6F76));
    });

    test('Schrift auf hellen Markenfarben ist dunkel (Netto-Gelb)', () {
      expect(chainTextColorFor(SupermarketChain.netto), isNot(Colors.white));
      expect(chainTextColorFor(SupermarketChain.rewe), Colors.white);
    });

    testWidgets('Marker zeigt den Kettennamen ohne Antippen', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: kStoreMarkerWidth,
              height: kStoreMarkerHeight,
              child: StoreMarker(store: _s('a', SupermarketChain.aldi_sued), selected: false, visible: true, onTap: () {}),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('ALDI SÜD'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Kachel-Lader', () {
    tearDown(StoreDirectory.reset);

    test('lädt nur Kacheln im Ausschnitt und merkt sie sich', () async {
      final reads = <String>[];
      StoreDirectory.reset();
      StoreDirectory.readAsset = (path) async {
        reads.add(path);
        if (path.endsWith('index.json')) {
          return '{"tileDeg":0.5,"generated":"2026-12-25","fields":["id","chain","name","address","lat","lon","size"],'
              '"tiles":{"99_15":1,"105_26":1}}';
        }
        if (path.endsWith('99_15.json')) return '{"rows":[["a","rewe","REWE","",49.96,7.9,"L"]]}';
        if (path.endsWith('105_26.json')) return '{"rows":[["b","lidl","Lidl","",52.52,13.4,""]]}';
        throw Exception('fehlt: $path');
      };
      await StoreDirectory.load();
      await StoreDirectory.ensureAround(49.96, 7.9, 5);
      expect(StoreDirectory.all.map((s) => s.id), ['a']);
      expect(StoreDirectory.byId('a')!.size, StoreSize.large);
      expect(reads.where((r) => r.contains('105_26')), isEmpty, reason: 'Berlin nicht geladen');
      await StoreDirectory.ensureAround(49.96, 7.9, 5);
      expect(reads.where((r) => r.contains('99_15')), hasLength(1), reason: 'aus dem Speicher');
      await StoreDirectory.ensureAround(52.52, 13.4, 5);
      expect(StoreDirectory.byId('b')!.size, isNull, reason: 'leere Größe = unbekannt');
    });

    test('zu großer Ausschnitt lädt nichts (ganz Deutschland)', () async {
      StoreDirectory.reset();
      StoreDirectory.readAsset = (path) async =>
          '{"tileDeg":0.5,"fields":["id","chain","name","address","lat","lon"],"tiles":{"99_15":1}}';
      await StoreDirectory.load();
      final ok = await StoreDirectory.loadArea((south: 47.0, west: 5.0, north: 55.0, east: 15.0));
      expect(ok, isFalse);
      expect(StoreDirectory.all, isEmpty);
    });

    test('fehlgeschlagene Kachel wird gemeldet, nicht erfunden', () async {
      StoreDirectory.reset();
      StoreDirectory.readAsset = (path) async {
        if (path.endsWith('index.json')) {
          return '{"tileDeg":0.5,"fields":["id","chain","name","address","lat","lon"],"tiles":{"99_15":1}}';
        }
        throw Exception('offline');
      };
      await StoreDirectory.load();
      final box = StoreDirectory.boxAround(49.96, 7.9, 5);
      await StoreDirectory.loadArea(box);
      expect(StoreDirectory.hasFailures(box), isTrue);
      expect(StoreDirectory.all, isEmpty);
    });
  });
}
