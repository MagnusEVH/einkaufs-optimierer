// app/lib/core/services/my_places_service.dart
//
// "Meine Orte": Zuhause und Arbeit für die Arbeitsroute. Nur auf diesem
// Gerät gespeichert, nie auf dem Server (Wohn- und Arbeitsort sind sensibel).

import 'package:flutter/foundation.dart';

import 'location_service.dart';
import 'preferences_storage.dart';

class Place {
  final String label;
  final double latitude;
  final double longitude;
  const Place({required this.label, required this.latitude, required this.longitude});

  UserLocation get location => UserLocation(latitude: latitude, longitude: longitude);

  Map<String, dynamic> toJson() => {'label': label, 'lat': latitude, 'lon': longitude};

  static Place? fromJson(Object? j) {
    if (j is! Map) return null;
    final rawLat = j['lat'], rawLon = j['lon'];
    final lat = rawLat is num ? rawLat.toDouble() : null;
    final lon = rawLon is num ? rawLon.toDouble() : null;
    if (lat == null || lon == null || lat.abs() > 90 || lon.abs() > 180) return null;
    return Place(label: j['label']?.toString() ?? '', latitude: lat, longitude: lon);
  }
}

class MyPlacesService {
  MyPlacesService._();

  static const _key = 'my_places_v1';

  static Place? _home;
  static Place? _work;

  /// Steigt bei jeder Änderung, damit Screens neu zeichnen.
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static Place? get home => _home;
  static Place? get work => _work;
  static bool get hasBoth => _home != null && _work != null;

  static Future<void> load() async {
    final raw = await PreferencesStorage.loadJson(_key);
    if (raw is Map) {
      _home = Place.fromJson(raw['home']);
      _work = Place.fromJson(raw['work']);
      revision.value++;
    }
  }

  static Future<void> setHome(Place? p) async {
    _home = p;
    await _save();
  }

  static Future<void> setWork(Place? p) async {
    _work = p;
    await _save();
  }

  static Future<void> _save() async {
    revision.value++;
    await PreferencesStorage.saveJson(_key, {
      if (_home != null) 'home': _home!.toJson(),
      if (_work != null) 'work': _work!.toJson(),
    });
  }

  @visibleForTesting
  static void reset() {
    _home = null;
    _work = null;
  }
}
