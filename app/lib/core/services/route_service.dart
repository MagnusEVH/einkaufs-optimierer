// app/lib/core/services/route_service.dart
//
// Straßenentfernungen und Adresssuche über die Supabase-Funktion "wegplaner"
// (OpenRouteService, Schlüssel nur auf dem Server). Ohne Konto, ohne Server
// oder bei Fehlern rechnet die App mit Luftlinie × 1,3 und sagt das.

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/store.dart';
import '../models/user_preferences.dart';
import 'location_service.dart';
import 'my_places_service.dart';
import 'optimizer_service.dart';
import 'supabase_service.dart';

class RouteException implements Exception {
  final String message;
  RouteException(this.message);
  @override
  String toString() => message;
}

class RouteService {
  RouteService._();

  /// Höchstens so viele Märkte gehen in die Entfernungsmatrix (plus Start und Ziel).
  static const maxMatrixStores = 48;

  /// Straßendaten gibt es nur mit Konto (die Funktion prüft das Konto).
  static bool get available => SupabaseService.client != null && SupabaseService.isSignedIn;

  static String profileFor(String transportMode) => switch (transportMode) {
        'bike' => 'bike',
        'walk' => 'walk',
        _ => 'car',
      };

  /// Adresssuche (nur Deutschland).
  static Future<List<Place>> geocode(String text) async {
    final c = SupabaseService.client;
    if (c == null || !SupabaseService.isSignedIn) {
      throw RouteException('Adresssuche geht nur mit Konto. Alternativ „Aktuellen Standort verwenden“.');
    }
    try {
      final r = await c.functions.invoke('wegplaner', body: {'mode': 'geocode', 'text': text});
      final data = (r.data as Map?)?.cast<String, dynamic>() ?? const {};
      return [
        for (final e in (data['results'] as List? ?? const []))
          if (Place.fromJson({'label': (e as Map)['label'], 'lat': e['lat'], 'lon': e['lon']}) case final p?) p,
      ];
    } on FunctionException catch (e) {
      throw RouteException(e.status == 401 ? 'Bitte neu anmelden.' : 'Adresssuche gerade nicht erreichbar (${e.status}).');
    }
  }

  /// Rahmen für Hin- oder Rückweg. Holt für Start, Ziel und die Märkte im
  /// Korridor eine Entfernungsmatrix; ohne Server bleibt es bei der Schätzung.
  static Future<TripFrame> commuteFrame({
    required UserLocation from,
    required UserLocation to,
    required UserPreferences preferences,
    required List<Store> stores,
    Set<String> excludedStoreIds = const {},
    DateTime? departure,
    Future<Map<String, dynamic>?> Function(List<List<double>> points, String profile)? fetchMatrix,
  }) async {
    final estimate = TripFrame.commute(from, to, departure: departure);
    final fetch = fetchMatrix ?? (available ? _fetchMatrix : null);
    if (fetch == null) return estimate;

    final candidates = OptimizerService.candidateStores(
      userLocation: from,
      preferences: preferences,
      stores: stores,
      excludedStoreIds: excludedStoreIds,
      frame: estimate,
    )..sort((a, b) => estimate.crowDetour(a).compareTo(estimate.crowDetour(b)));
    if (candidates.isEmpty) return estimate;

    final points = <List<double>>[
      [from.latitude, from.longitude],
      [to.latitude, to.longitude],
      for (final s in candidates.take(maxMatrixStores)) [s.latitude, s.longitude],
    ];
    try {
      final data = await fetch(points, profileFor(preferences.transportMode));
      final matrix = data?['distances'];
      if (matrix is! List || matrix.length != points.length) return estimate;
      final index = <String, int>{};
      for (var i = 0; i < points.length; i++) {
        index.putIfAbsent(_key(points[i][0], points[i][1]), () => i);
      }
      double? road(double lat1, double lon1, double lat2, double lon2) {
        final i = index[_key(lat1, lon1)], j = index[_key(lat2, lon2)];
        if (i == null || j == null) return null;
        final row = matrix[i];
        if (row is! List || j >= row.length) return null;
        final v = row[j];
        return v is num ? v.toDouble() : null;
      }

      return TripFrame.commute(from, to, roadDistance: road, departure: departure);
    } catch (e) {
      debugPrint('Wegplaner nicht erreichbar, schätze: $e');
      return estimate;
    }
  }

  static String _key(double lat, double lon) => '${lat.toStringAsFixed(5)},${lon.toStringAsFixed(5)}';

  static Future<Map<String, dynamic>?> _fetchMatrix(List<List<double>> points, String profile) async {
    final r = await SupabaseService.client!.functions.invoke(
      'wegplaner',
      body: {'mode': 'matrix', 'points': points, 'profile': profile},
    );
    return (r.data as Map?)?.cast<String, dynamic>();
  }
}
