import 'package:einkaufs_optimierer/features/profile/legal_screen.dart';
import 'package:einkaufs_optimierer/features/stores_map/map_tile_style.dart';
import 'package:einkaufs_optimierer/features/stores_map/widgets/map_filter_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Kartenkopf: Suchfeld, eine Chip-Zeile, kein Gebietsfilter', (tester) async {
    var searched = 0;
    var chain = 'Alle';
    await tester.binding.setSurfaceSize(const Size(390, 844)); // iPhone-Breite
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(
          builder: (ctx, set) => MapFilterBar(
            activeChainFilter: chain,
            onChainFilterSelected: (c) => set(() => chain = c),
            onSearch: () => searched++,
          ),
        ),
      ),
    ));
    expect(find.text('Wo gibt es …?'), findsOneWidget);
    expect(find.text('Alle Gebiete'), findsNothing, reason: 'ganz Deutschland, keine Gebietswahl');
    expect(find.text('Alle'), findsNothing, reason: 'kein eigener "Alle"-Chip');

    await tester.tap(find.text('Wo gibt es …?'));
    expect(searched, 1);

    await tester.tap(find.text('Mit Preisen'));
    await tester.pump();
    expect(chain, 'Mit Preisen');
    await tester.tap(find.text('Mit Preisen'));
    await tester.pump();
    expect(chain, 'Alle', reason: 'nochmal tippen hebt den Filter auf');

    // Weitere Kategorien rechts: per Wischen erreichbar
    await tester.dragUntilVisible(find.text('Bio'), find.byType(ListView), const Offset(-200, 0));
    await tester.tap(find.text('Bio'));
    await tester.pump();
    expect(chain, 'Bio');
    expect(tester.takeException(), isNull, reason: 'kein Überlauf bei 390 px');
  });

  testWidgets('Rechtliches nennt OSM, CARTO, Esri und openrouteservice', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LegalScreen()));
    for (final t in ['OpenStreetMap', 'CARTO', 'Esri', 'openrouteservice']) {
      expect(find.textContaining(t), findsWidgets, reason: t);
    }
  });

  test('Namensnennung je Kartenstil', () {
    expect(tileAttributionFor(TileStyle.voyager), contains('OpenStreetMap'));
    expect(tileAttributionFor(TileStyle.voyager), contains('CARTO'));
    expect(tileAttributionFor(TileStyle.satellite), contains('Esri'));
    expect(tileAttributionFor(TileStyle.satellite), contains('OpenStreetMap'), reason: 'Läden kommen aus OSM');
    expect(tileStyleLabel(TileStyle.voyager), 'Standard');
  });
}
