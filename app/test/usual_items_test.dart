// "Wie gewohnt": eigene Artikel zuerst, dann übliche.

import 'package:einkaufs_optimierer/core/services/catalog_service.dart';
import 'package:einkaufs_optimierer/core/services/preferences_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PreferencesStorage.simulateReload();
    CatalogService.clearUsage();
    await CatalogService.loadCatalog();
  });

  List<String> names([int limit = 8]) => [for (final a in CatalogService.usualItems(limit: limit)) a.name];

  test('Kaputter Zeitwert im Speicher stört nicht', () async {
    SharedPreferences.setMockInitialValues({'item_usage_v1': '{"Reis":{"n":1,"t":99999999999999999}}'});
    PreferencesStorage.simulateReload();
    await CatalogService.loadUsage();
    expect(names(), contains('Milch'));
  });

  test('Ohne Nutzung stehen die üblichen Artikel da', () {
    expect(names(), ['Milch', 'Brot', 'Bananen', 'Eier', 'Butter', 'Tomaten', 'Nudeln', 'Kaffee']);
    expect(names(3), ['Milch', 'Brot', 'Bananen']);
  });

  test('Eigenes zuerst, Synonyme und Wahl zählen zusammen, nichts doppelt, Unbekanntes nicht', () async {
    await CatalogService.recordUse('Eier');
    await CatalogService.recordUse('Klopapier');
    await CatalogService.recordUse('Toilettenpapier');
    await CatalogService.recordUse('Nudeln · Barilla');
    await CatalogService.recordUse('Nudeln');
    await CatalogService.recordUse('Nudeln');
    await CatalogService.recordUse('Geschenk für Oma');
    expect(names(), ['Nudeln', 'Toilettenpapier', 'Eier', 'Milch', 'Brot', 'Bananen', 'Butter', 'Tomaten']);
  });

  test('Lange nicht Gekauftes fällt zurück', () async {
    final alt = DateTime.now().subtract(const Duration(days: 200));
    for (var i = 0; i < 5; i++) {
      await CatalogService.recordUse('Gurke', now: alt);
    }
    await CatalogService.recordUse('Reis');
    expect(names(2), ['Reis', 'Gurke']);
  });

  test('Bisherige Zählung je Produkt gilt weiter und zählt nicht doppelt', () async {
    final milch = CatalogService.products.firstWhere((p) => p.name.startsWith('Frische Vollmilch'));
    await CatalogService.recordUsage(milch.id);
    await CatalogService.recordUse('Milch');
    await CatalogService.recordUse('Gurke');
    await CatalogService.recordUse('Gurke');
    expect(names(2), ['Gurke', 'Milch']);
    CatalogService.clearUsage();
    await CatalogService.recordUsage(milch.id);
    expect(names(1), ['Milch']);
  });

  test('Übersteht das Neuladen und steht im Datenauszug', () async {
    await CatalogService.recordUse('Gurke');
    CatalogService.clearUsage();
    PreferencesStorage.simulateReload();
    await CatalogService.loadUsage();
    expect(names(1), ['Gurke']);
    expect((await PreferencesStorage.exportAll())['item_usage_v1'], contains('Gurke'));
  });
}
