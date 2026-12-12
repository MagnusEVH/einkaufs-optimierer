// app/lib/core/services/brand_directory.dart
//
// Produktauswahl Schritt 5, Teil C (Freigabe Magnus 12.12.): Marken je
// Warengruppe aus Open Food Facts, erzeugt von scrapers/off_brands.js nach
// app/assets/brands_off.json. Ohne Preise: Wer so eine Marke wählt, hat sie
// auf der Liste; gerechnet wird mit dem günstigsten der Warengruppe.
//
// Daten: Open Food Facts, Open Database License (ODbL), Namensnennung unter
// Profil → Rechtliches.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class BrandDirectory {
  static const asset = 'assets/brands_off.json';

  static Map<String, List<String>> _byGroup = const {};
  static List<String> _all = const [];

  /// Marken einer Warengruppe, häufigste zuerst (leer, wenn unbekannt).
  static List<String> forGroup(String groupName) => _byGroup[groupName] ?? const [];

  /// Alle bekannten Marken, längste zuerst (zum Erkennen in Titeln).
  static List<String> get all => _all;

  static Future<void> load() async {
    try {
      use(json.decode(await rootBundle.loadString(asset)) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('[BrandDirectory] keine Markenliste: $e');
    }
  }

  /// Daten setzen (auch für Tests).
  @visibleForTesting
  static void use(Map<String, dynamic> data) {
    final groups = (data['groups'] as Map?)?.cast<String, dynamic>() ?? const {};
    _byGroup = {
      for (final e in groups.entries) e.key: [for (final b in (e.value as List)) '$b'],
    };
    _all = {for (final l in _byGroup.values) ...l}.toList()..sort((a, b) => b.length.compareTo(a.length));
  }
}
