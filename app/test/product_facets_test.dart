// Produktauswahl mit "Anpassen": Grundartikel antippen genügt ("Skyr"),
// "Anpassen" führt Stufe für Stufe zu Marke, Sorte, Größe.

import 'package:einkaufs_optimierer/core/models/loyalty_wallet.dart';
import 'package:einkaufs_optimierer/core/models/store.dart';
import 'package:einkaufs_optimierer/core/services/brand_directory.dart';
import 'package:einkaufs_optimierer/core/services/catalog_service.dart';
import 'package:einkaufs_optimierer/core/services/item_groups.dart';
import 'package:einkaufs_optimierer/core/services/offer_products.dart';
import 'package:einkaufs_optimierer/core/services/optimizer_service.dart';
import 'package:einkaufs_optimierer/core/services/product_facets.dart';
import 'package:einkaufs_optimierer/features/shopping_list/shopping_list_controller.dart';
import 'package:einkaufs_optimierer/features/shopping_list/shopping_list_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_test/flutter_test.dart' as ft show group;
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

  ft.group('Schritt 5 A: Marken aus übernommenen Angeboten', () {
    final today = DateTime.now();
    WeeklyOffer offer(String id, String title, int cents, {String? productId, int days = 3}) => WeeklyOffer(
          id: id,
          chain: SupermarketChain.rewe,
          productName: title,
          title: title,
          discountPriceCents: cents,
          regularPriceCents: cents + 50,
          discountPercent: 20,
          productId: productId,
          validFrom: today.subtract(const Duration(days: 1)),
          validTo: today.add(Duration(days: days)),
        );
    tearDown(() => OfferProducts.testOffers = null);

    test('Angebot ohne Katalog-Zuordnung erweitert die Marken, mit Preis und Hinweis', () {
      OfferProducts.testOffers = [
        offer('imp-1', 'LINDT Excellence Schokolade 70% 100g', 199),
        offer('imp-2', 'Milka Alpenmilch Schokolade 100g', 99, productId: 'already-in-catalog'),
        offer('imp-3', 'Gouda jung 400g', 299),
        offer('imp-4', 'Alte Schokolade 100g', 10, days: -2),
      ];
      final r = Refinement(group('Schokolade'));
      expect(r.values(Facet.brand), containsAll(['Lindt', 'Milka', 'Eigenmarke']));
      expect(r.values(Facet.brand), isNot(contains('Alte')), reason: 'abgelaufen');
      expect(r.fromPrice(Facet.brand, 'Lindt'), 199);
      expect(r.offerOnlyChains(Facet.brand, 'Lindt'), ['rewe']);
      expect(r.offerOnlyChains(Facet.brand, 'Milka'), isEmpty, reason: 'Milka steht im Katalog');

      final lindt = r.pick(Facet.brand, 'Lindt');
      expect(lindt.unique?.id, 'offer:imp-1');
      expect(OptimizerService.unitPrice(lindt.unique, SupermarketChain.rewe, today), 199, reason: 'Optimierer rechnet mit dem Angebot');
      expect(OptimizerService.unitPrice(lindt.unique, SupermarketChain.lidl, today), isNull);
      expect(lindt.label, startsWith('Schokolade · Lindt'));
      expect(Refinement.parse(lindt.label)?.unique?.id, 'offer:imp-1', reason: 'Name auf der Liste findet das Angebot wieder');
    });

    test('Angebot abgelaufen: Wahl bleibt im Namen, Preis fällt auf die Warengruppe zurück', () {
      OfferProducts.testOffers = [offer('imp-1', 'LINDT Excellence Schokolade 70% 100g', 199)];
      final label = Refinement(group('Schokolade')).pick(Facet.brand, 'Lindt').label;
      OfferProducts.testOffers = const [];
      final p = CatalogService.matchRawText(label);
      expect(p, isNotNull);
      expect(group('Schokolade').products.map((x) => x.id), contains(p!.id));
    });

    test('Marke im Titel: bekannte Marke, sonst erstes Wort', () {
      expect(OfferProducts.brandOf('RITTER SPORT Bunte Vielfalt 100g', ['Ritter Sport']), 'Ritter Sport');
      expect(OfferProducts.brandOf('LINDT Excellence 100g', const []), 'Lindt');
      expect(ItemGroups.groupNameForText('Ritter Sport Nuss 100g'), 'Schokolade');
      expect(ItemGroups.groupNameForText('Geschenkpapier'), isNull);
    });
  });

  ft.group('Schritt 5 C: Markenliste aus Open Food Facts', () {
    tearDown(() => BrandDirectory.use(const {'groups': {}}));

    test('Marken aus der Liste stehen hinter denen mit Preis, ohne Preis, Wahl führt zum Ende', () {
      BrandDirectory.use({
        'groups': {
          'Schokolade': ['Milka', 'Lindt', 'Rapunzel'],
        },
      });
      final r = Refinement(group('Schokolade'));
      final brands = r.values(Facet.brand);
      expect(brands.where((b) => b == 'Milka').length, 1, reason: 'keine doppelten Marken');
      expect(brands.indexOf('Lindt'), greaterThan(brands.indexOf('Milka')), reason: 'mit Preis zuerst');
      expect(r.isListedOnly(Facet.brand, 'Lindt'), isTrue);
      expect(r.isListedOnly(Facet.brand, 'Milka'), isFalse);
      expect(r.fromPrice(Facet.brand, 'Lindt'), isNull);

      final lindt = r.pick(Facet.brand, 'Lindt');
      expect(lindt.next, isNull, reason: 'ohne Produkte keine weiteren Stufen');
      expect(lindt.label, 'Schokolade · Lindt');
      expect(Refinement.parse('Schokolade · Lindt')?.picks[Facet.brand], 'Lindt');

      // Gerechnet wird mit dem günstigsten der Warengruppe
      final p = CatalogService.matchRawText('Schokolade · Lindt');
      expect(group('Schokolade').products.map((x) => x.id), contains(p?.id));
    });

    test('Liste hilft, Marken in Angebotstiteln zu erkennen', () {
      BrandDirectory.use({
        'groups': {
          'Schokolade': ['Lindt'],
        },
      });
      expect(BrandDirectory.all, contains('Lindt'));
      expect(BrandDirectory.forGroup('Gibt es nicht'), isEmpty);
    });
  });
}
