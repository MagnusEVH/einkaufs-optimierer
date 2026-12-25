// app/lib/core/services/store_directory.dart
//
// Alle Läden in Deutschland aus OpenStreetMap, als Kacheln zu 0,5° × 0,5°
// unter assets/stores/ (erzeugt von scrapers/osm_stores.js). Geladen wird nur,
// was gebraucht wird: der Kartenausschnitt oder der Umkreis um einen Ort.
// Geladene Kacheln bleiben im Speicher (begrenzt, älteste fliegen raus); im
// Browser hält der Cache-Worker (web/sw.js) sie zusätzlich für offline.
//
// Daten: © OpenStreetMap-Mitwirkende, ODbL 1.0.

import 'dart:collection';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../models/store.dart';

/// Ausschnitt in Grad (Süd, West, Nord, Ost).
typedef GeoBox = ({double south, double west, double north, double east});

class StoreDirectory {
  StoreDirectory._();

  static const indexPath = 'assets/stores/index.json';
  static String tilePath(String key) => 'assets/stores/$key.json';

  /// Höchstens so viele Kacheln im Speicher (eine Großstadt-Kachel hat ~1.000 Läden).
  static const maxTilesInMemory = 120;

  /// Mehr Kacheln lädt ein einzelner Aufruf nicht (schützt vor „ganz Deutschland laden“).
  static const maxTilesPerRequest = 36;

  /// Austauschbar für Tests.
  static Future<String> Function(String path) readAsset = rootBundle.loadString;

  static double tileDeg = 0.5;
  static List<String> _fields = const [];
  static Map<String, int> _tileCounts = const {};
  static bool _indexLoaded = false;
  static String generated = '';

  // LinkedHashMap: Reihenfolge = zuletzt benutzt (für das Entfernen alter Kacheln).
  static final LinkedHashMap<String, List<Store>> _tiles = LinkedHashMap();
  static final Map<String, Future<void>> _pending = {};
  static final Set<String> _failed = {};

  static List<Store>? _allCache;
  static Map<String, Store>? _byIdCache;

  /// Zählt hoch, sobald Kacheln dazukommen oder wegfallen (Karte, Listen hören darauf).
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  /// Alle bisher geladenen Läden (nicht ganz Deutschland, siehe [loadArea]/[ensureAround]).
  static List<Store> get all => _allCache ??= List.unmodifiable([for (final t in _tiles.values) ...t]);

  static Store? byId(String id) => (_byIdCache ??= {for (final s in all) s.id: s})[id];

  /// Index gelesen? Ohne Index gibt es keine Läden (Fehler in [indexError]).
  static bool get ready => _indexLoaded;
  static String? indexError;

  /// Kacheln, die sich nicht laden ließen (Anzeige „konnten nicht geladen werden“).
  static Set<String> get failedTiles => Set.unmodifiable(_failed);

  /// Liest nur den Index (Kachelliste); die Läden kommen später je Ausschnitt.
  static Future<void> load() async {
    if (_indexLoaded) return;
    try {
      final json = jsonDecode(await readAsset(indexPath)) as Map<String, dynamic>;
      tileDeg = (json['tileDeg'] as num?)?.toDouble() ?? 0.5;
      _fields = (json['fields'] as List).cast<String>();
      _tileCounts = (json['tiles'] as Map).map((k, v) => MapEntry(k as String, (v as num).toInt()));
      generated = json['generated']?.toString() ?? '';
      _indexLoaded = true;
      indexError = null;
    } catch (e) {
      indexError = '$e';
      debugPrint('Ladenverzeichnis nicht geladen: $e');
    }
  }

  static String tileKey(double lat, double lon) => '${(lat / tileDeg).floor()}_${(lon / tileDeg).floor()}';

  /// Schlüssel aller Kacheln mit Läden, die den Ausschnitt berühren.
  static List<String> tileKeysFor(GeoBox box) {
    final y0 = (box.south / tileDeg).floor(), y1 = (box.north / tileDeg).floor();
    final x0 = (box.west / tileDeg).floor(), x1 = (box.east / tileDeg).floor();
    return [
      for (var y = y0; y <= y1; y++)
        for (var x = x0; x <= x1; x++)
          if (_tileCounts.containsKey('${y}_$x')) '${y}_$x',
    ];
  }

  /// Anzahl Kacheln (auch leere), die der Ausschnitt berührt.
  static int tileSpan(GeoBox box) =>
      ((box.north / tileDeg).floor() - (box.south / tileDeg).floor() + 1) *
      ((box.east / tileDeg).floor() - (box.west / tileDeg).floor() + 1);

  /// Ausschnitt geladen? (Alle Kacheln da oder fehlgeschlagen.)
  static bool isLoaded(GeoBox box) => tileKeysFor(box).every((k) => _tiles.containsKey(k) || _failed.contains(k));

  /// Fehlgeschlagene Kacheln im Ausschnitt.
  static bool hasFailures(GeoBox box) => tileKeysFor(box).any(_failed.contains);

  /// Lädt die Kacheln des Ausschnitts (bereits geladene kommen aus dem Speicher).
  /// Gibt false zurück, wenn der Ausschnitt zu groß ist (zu weit herausgezoomt).
  static Future<bool> loadArea(GeoBox box, {bool retryFailed = false}) async {
    await load();
    if (!_indexLoaded) return false;
    if (tileSpan(box) > maxTilesPerRequest) return false;
    final keys = tileKeysFor(box);
    if (retryFailed) _failed.removeAll(keys);
    for (final k in keys) {
      final t = _tiles.remove(k);
      if (t != null) _tiles[k] = t; // als zuletzt benutzt markieren
    }
    await Future.wait([for (final k in keys) if (!_tiles.containsKey(k) && !_failed.contains(k)) _loadTile(k)]);
    _evict(keep: keys.toSet());
    return true;
  }

  /// Läden im Umkreis [radiusKm] um einen Ort laden (Optimierer, Listen).
  static Future<void> ensureAround(double lat, double lon, double radiusKm) =>
      loadArea(boxAround(lat, lon, radiusKm));

  /// Läden für eine Strecke laden (Arbeitsweg): Rechteck um beide Punkte plus [marginKm].
  static Future<void> ensureBetween(double lat1, double lon1, double lat2, double lon2, double marginKm) {
    final a = boxAround(lat1, lon1, marginKm), b = boxAround(lat2, lon2, marginKm);
    return loadArea((
      south: math.min(a.south, b.south),
      west: math.min(a.west, b.west),
      north: math.max(a.north, b.north),
      east: math.max(a.east, b.east),
    ));
  }

  /// Ausschnitt um einen Punkt mit [radiusKm] Rand.
  static GeoBox boxAround(double lat, double lon, double radiusKm) {
    final dLat = radiusKm / 111.32;
    final dLon = radiusKm / (111.32 * math.max(0.2, math.cos(lat * math.pi / 180)));
    return (south: lat - dLat, west: lon - dLon, north: lat + dLat, east: lon + dLon);
  }

  /// Geladene Läden im Ausschnitt.
  static List<Store> storesIn(GeoBox box) => [
        for (final k in tileKeysFor(box))
          for (final s in _tiles[k] ?? const <Store>[])
            if (s.latitude >= box.south && s.latitude <= box.north && s.longitude >= box.west && s.longitude <= box.east) s,
      ];

  static Future<void> _loadTile(String key) {
    return _pending[key] ??= () async {
      try {
        loadTileFromString(key, await readAsset(tilePath(key)));
      } catch (e) {
        _failed.add(key);
        debugPrint('Ladenkachel $key nicht geladen: $e');
        _changed();
      } finally {
        _pending.remove(key);
      }
    }();
  }

  /// Liest eine Kachel { rows: [[...], ...] } mit den Spalten aus dem Index.
  static void loadTileFromString(String key, String raw) {
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final fields = json['fields'] != null ? (json['fields'] as List).cast<String>() : _fields;
    _tiles[key] = parseRows(fields, json['rows'] as List);
    _failed.remove(key);
    _changed();
  }

  /// Zeilen im kompakten Format in Läden umwandeln.
  static List<Store> parseRows(List<String> fields, List rows) {
    int col(String name) => fields.indexOf(name);
    final iId = col('id'), iChain = col('chain'), iName = col('name'), iAddr = col('address');
    final iLat = col('lat'), iLon = col('lon'), iPlz = col('postal_code'), iCity = col('city');
    final iDistrict = col('district'), iHours = col('opening_hours'), iCluster = col('cluster');
    final iRegion = col('region'), iSize = col('size');
    String? text(List row, int i) {
      if (i < 0 || i >= row.length) return null;
      final v = row[i]?.toString() ?? '';
      return v.isEmpty ? null : v;
    }

    return [
      for (final r in rows)
        () {
          final row = r as List;
          final chain = SupermarketChain.fromString(row[iChain] as String);
          final cluster = iCluster >= 0 ? (row[iCluster] as num?)?.toInt() ?? 0 : 0;
          final city = text(row, iCity);
          final district = text(row, iDistrict);
          return Store(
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
            region: text(row, iRegion),
            size: StoreSize.fromCode(text(row, iSize)),
          );
        }(),
    ];
  }

  static void _evict({required Set<String> keep}) {
    var removed = false;
    while (_tiles.length > maxTilesInMemory) {
      final oldest = _tiles.keys.firstWhere((k) => !keep.contains(k), orElse: () => '');
      if (oldest.isEmpty) break;
      _tiles.remove(oldest);
      removed = true;
    }
    if (removed) _changed();
  }

  static void _changed() {
    _allCache = null;
    _byIdCache = null;
    revision.value++;
  }

  /// Für Tests: Läden direkt setzen (eine Kachel je Laden-Position).
  @visibleForTesting
  static void setForTest(List<Store> stores) {
    reset();
    _indexLoaded = true;
    final counts = <String, int>{};
    for (final s in stores) {
      final k = tileKey(s.latitude, s.longitude);
      _tiles.putIfAbsent(k, () => []).add(s);
      counts[k] = (counts[k] ?? 0) + 1;
    }
    _tileCounts = counts;
    _changed();
  }

  @visibleForTesting
  static void reset() {
    _tiles.clear();
    _pending.clear();
    _failed.clear();
    _tileCounts = const {};
    _fields = const [];
    _indexLoaded = false;
    indexError = null;
    readAsset = rootBundle.loadString;
    _changed();
  }
}
