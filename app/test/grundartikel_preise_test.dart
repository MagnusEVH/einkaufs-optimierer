// Alltagsartikel zusammen mit dem Preis-Katalog: Reihenfolge der Vorschläge,
// keine Preise von anderen Waren.

import 'package:einkaufs_optimierer/core/models/list_item.dart';
import 'package:einkaufs_optimierer/core/services/catalog_service.dart';
import 'package:einkaufs_optimierer/core/services/grundartikel.dart';
import 'package:einkaufs_optimierer/features/shopping_list/shopping_list_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await CatalogService.loadCatalog();
    });

    test('direkter Alltagsartikel steht über ungefähren Preis-Treffern', () {
      final s = suggestItems('gulasch');
      expect(s.basicsFirst, isTrue);
      expect(s.basics.first.name, 'Gulasch');
      expect(suggestItems('milch').basicsFirst, isFalse, reason: 'Milch hat Preise');
      for (final q in ['kart', 'schwein', 'wurst', 'käse']) {
        final r = suggestItems(q);
        expect(r.groups.length + r.basics.length, lessThanOrEqualTo(6), reason: q);
      }
    });

    test('kein Preis von einer anderen Ware', () {
      for (final t in ['Wiener Schnitzel', 'Brauner Zucker', 'Gekochte Eier', 'Pre-Milch', 'Burger-Patties', 'Zimt', 'Saft']) {
        expect(CatalogService.matchRawText(t), isNull, reason: t);
      }
      for (final t in ['Milch', 'Joghurt', 'Kaffee', 'Espresso', 'Haferflocken', 'Hähnchenbrust', 'Reis']) {
        expect(CatalogService.matchRawText(t), isNotNull, reason: t);
      }
    });

    test('kein Alltagsartikel verlangt "Bitte prüfen"', () {
      for (final a in Grundartikel.all) {
        for (final k in [a.name, ...a.synonyms]) {
          expect(itemNeedsCheck(ShoppingListItem(id: k, listId: 'l', rawText: k, matchedProduct: CatalogService.matchRawText(k))), isFalse, reason: k);
        }
      }
    });
}
