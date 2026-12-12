// Schreibt die Warengruppen des Katalogs als Suchbegriffe für
// scrapers/off_brands.js nach build/off_groups.json.
// Aufruf: cd app && flutter test tool/off_brands/dump_groups_test.dart

import 'dart:convert';
import 'dart:io';

import 'package:einkaufs_optimierer/core/services/catalog_service.dart';
import 'package:einkaufs_optimierer/core/services/item_groups.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Warengruppen ausgeben', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await CatalogService.loadCatalog();
    final groups = [
      for (final g in ItemGroups.all) {'name': g.name, 'keywords': g.keywords, 'products': g.products.length},
    ];
    Directory('build').createSync(recursive: true);
    File('build/off_groups.json').writeAsStringSync(const JsonEncoder.withIndent(' ').convert(groups));
  });
}
