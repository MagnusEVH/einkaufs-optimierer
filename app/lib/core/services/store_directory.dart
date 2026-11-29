// app/lib/core/services/store_directory.dart
//
// Alle Läden in Rheinland-Pfalz aus OpenStreetMap (assets/stores_rlp_osm.json,
// erzeugt von scrapers/osm_stores_rlp.js). Ersetzt die frühere Handliste mit
// 49 Filialen, deren Koordinaten teils falsch waren.
//
// Daten: © OpenStreetMap-Mitwirkende, ODbL 1.0.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../models/store.dart';

class StoreDirectory {
  StoreDirectory._();

  static const assetPath = 'assets/stores_rlp_osm.json';

  static List<Store> _all = const [];
  static Map<String, Store> _byId = const {};
  static List<String> _districts = const [];
  static String generated = '';

  /// Alle Läden (leer, bis [load] gelaufen ist).
  static List<Store> get all => _all;

  /// Landkreise und kreisfreie Städte, alphabetisch.
  static List<String> get districts => _districts;

  static Store? byId(String id) => _byId[id];

  static Future<void> load() async {
    try {
      loadFromString(await rootBundle.loadString(assetPath));
    } catch (e) {
      debugPrint('Ladenliste nicht geladen: $e');
    }
  }

  /// Liest das kompakte Format { fields: [...], rows: [[...], ...] }.
  static void loadFromString(String raw) {
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final fields = (json['fields'] as List).cast<String>();
    int col(String name) => fields.indexOf(name);
    final iId = col('id'), iChain = col('chain'), iName = col('name'), iAddr = col('address');
    final iLat = col('lat'), iLon = col('lon'), iPlz = col('postal_code'), iCity = col('city');
    final iDistrict = col('district'), iHours = col('opening_hours'), iCluster = col('cluster');
    String? text(List row, int i) {
      if (i < 0 || i >= row.length) return null;
      final v = row[i]?.toString() ?? '';
      return v.isEmpty ? null : v;
    }

    final stores = <Store>[];
    for (final r in (json['rows'] as List)) {
      final row = r as List;
      final chain = SupermarketChain.fromString(row[iChain] as String);
      final cluster = iCluster >= 0 ? (row[iCluster] as num?)?.toInt() ?? 0 : 0;
      final city = text(row, iCity);
      final district = text(row, iDistrict);
      stores.add(Store(
        id: row[iId] as String,
        chain: chain,
        name: text(row, iName) ?? chain.displayName,
        address: text(row, iAddr) ?? (city ?? district ?? 'Adresse unbekannt'),
        latitude: (row[iLat] as num).toDouble(),
        longitude: (row[iLon] as num).toDouble(),
        clusterNum: cluster > 0 ? cluster : null,
        postalCode: text(row, iPlz),
        city: city,
        district: district,
        openingHours: text(row, iHours),
      ));
    }
    _all = List.unmodifiable(stores);
    _byId = {for (final s in stores) s.id: s};
    _districts = ({for (final s in stores) if (s.district != null) s.district!}.toList()..sort());
    generated = json['generated']?.toString() ?? '';
  }

  @visibleForTesting
  static void setForTest(List<Store> stores) {
    _all = List.unmodifiable(stores);
    _byId = {for (final s in stores) s.id: s};
    _districts = ({for (final s in stores) if (s.district != null) s.district!}.toList()..sort());
  }
}
