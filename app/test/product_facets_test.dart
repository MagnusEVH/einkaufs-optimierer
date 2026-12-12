// Produktauswahl mit "Anpassen": Grundartikel antippen genügt ("Skyr"),
// "Anpassen" führt Stufe für Stufe zu Marke, Sorte, Größe.

import 'package:einkaufs_optimierer/core/services/catalog_service.dart';
import 'package:einkaufs_optimierer/core/services/item_groups.dart';
import 'package:einkaufs_optimierer/core/services/product_facets.dart';
import 'package:einkaufs_optimierer/features/shopping_list/shopping_list_controller.dart';
import 'package:einkaufs_optimierer/features/shopping_list/shopping_list_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await CatalogService.loadCatalog();
  });

  ItemGroup group(String name) => ItemGroups.all.firstWhere((g) => g.name == name);

  test('Schokolade: erst Marke, nur passende Werte, Milka führt zu Alpenmilch', () {
    final r = Refinement(group('Schokolade'));
    expect(r.next, Facet.brand);
    expect(r.values(Facet.brand), containsAll(['Milka', 'Eigenmarke']));
    final milka = r.pick(Facet.brand, 'Milka');
    expect(milka.products.every((p) => p.brand == 'Milka'), isTrue);
    final done = milka.next == null ? milka : milka.pick(milka.next!, milka.values(milka.next!).first);
    expect(done.unique?.name, contains('Alpenmilch'));
    expect(done.label, 'Schokolade · Milka Alpenmilch');
  });

  test('Eigenmarke zeigt danach nur eigene Sorten, "Egal" überspringt eine Stufe', () {
    final r = Refinement(group('Schokolade')).pick(Facet.brand, 'Eigenmarke');
    expect(r.next, Facet.kind);
    expect(r.values(Facet.kind), isNot(contains('Alpenmilch')));
    final any = Refinement(group('Skyr')).pick(Facet.brand, anyValue);
    expect(any.label, 'Skyr', reason: 'Egal steht nicht im Namen');
    expect(any.next, isNotNull, reason: 'nach "Marke egal" geht es mit der Sorte weiter');
  });

  test('Name auf der Liste und Wahl passen zueinander (hin und zurück)', () {
    final r = Refinement(group('Skyr')).pick(Facet.brand, 'Eigenmarke');
    final back = Refinement.parse(r.label)!;
    expect(back.group.name, 'Skyr');
    expect(back.picks, {Facet.brand: 'Eigenmarke'});
    expect(Refinement.parse('Skyr')!.isRefined, isFalse);
    expect(Refinement.parse('Geschenk für Oma'), isNull);
  });

  test('Teilwahl: der Katalog sucht nur innerhalb der Wahl', () {
    final p = CatalogService.matchRawText('Skyr · Eigenmarke');
    expect(p, isNotNull);
    expect(p!.isPrivateLabel, isTrue);
    expect(p.name.toLowerCase(), contains('skyr'));
  });

  test('Älterer Eintrag mit fest gewählter Sorte öffnet mit dieser Wahl', () {
    final eier = group('Eier');
    final bio = eier.products.firstWhere((p) => p.isBio);
    final r = Refinement.ofItem('Eier', pinned: bio)!;
    expect(r.unique, bio);
  });

  testWidgets('Liste: "skyr" antippen legt nur Skyr an, "Anpassen" führt bis zur Sorte', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: ShoppingListScreen()),
    ));
    await tester.pumpAndSettle();

    // Einfach: antippen, fertig, kein Blatt
    await tester.enterText(find.byType(TextField).first, 'skyr');
    await tester.pump();
    await tester.tap(find.byKey(const Key('suggestion_Skyr')));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(container.read(shoppingListProvider).items.first.rawText, 'Skyr');

    // Anpassen: Schokolade → Milka
    await tester.enterText(find.byType(TextField).first, 'schoko');
    await tester.pump();
    await tester.tap(find.byKey(const Key('refine_Schokolade')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('refine_any_brand')), findsOneWidget);
    await tester.tap(find.byKey(const Key('refine_brand_Milka')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('refine_done')), findsOneWidget);
    final item = container.read(shoppingListProvider).items.first;
    expect(item.rawText, 'Schokolade · Milka Alpenmilch');
    expect(item.pinned, isTrue);
    expect(item.matchedProduct?.brand, 'Milka');

    // Zurück im Pfad: wieder alle Marken
    await tester.tap(find.byKey(const Key('refine_crumb_0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('refine_brand_Eigenmarke')), findsOneWidget);
    expect(container.read(shoppingListProvider).items.first.rawText, 'Schokolade');
  });
}
