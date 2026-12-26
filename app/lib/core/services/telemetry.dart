// app/lib/core/services/telemetry.dart
//
// Nutzungsdaten fürs Entwickler-Dashboard (Trichter, Pfade, Abbrüche).
//
// Was gesendet wird: Ereignisname ("item_added"), Bildschirm ("liste"),
// kleine Zusatzangaben ohne Freitext (keine Artikelnamen, keine E-Mail),
// eine zufällige Geräte-ID und eine Sitzungs-ID pro App-Start. Ziel ist nur
// das eigene Supabase-Projekt (Funktion track_events), kein Drittanbieter,
// keine Cookies.
//
// Nur mit Zustimmung (§ 25 TDDDG): Vorher wird nichts gesammelt und keine
// Geräte-ID angelegt. Die App fragt einmal (consent_prompt.dart); im Profil
// lässt es sich jederzeit umstellen. Aus = Geräte-ID gelöscht.
//
// Gesammelt wird in einer Warteschlange, gesendet alle 15 s, ab 20
// Ereignissen und wenn die App in den Hintergrund geht. Ohne Netz bleiben
// höchstens 200 Ereignisse liegen; was dann nicht ankommt, fällt weg.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:uuid/uuid.dart';

import 'app_version.dart';
import 'preferences_storage.dart';
import 'supabase_service.dart';

typedef TelemetrySink = Future<void> Function(List<Map<String, Object?>> batch);

class Telemetry {
  Telemetry._();

  static const _keyInstall = 'telemetry_install_id_v1';
  static const _keyConsent = 'telemetry_consent_v1';
  static const _keyFirsts = 'telemetry_firsts_v1';
  static const _uuid = Uuid();

  static String _install = _uuid.v4();
  static final String session = _uuid.v4();
  static bool _enabled = false;
  static bool _asked = false;

  /// Noch keine Antwort auf die Frage nach der Nutzungsmessung?
  static bool get needsDecision => !_asked;
  static bool get enabled => _enabled;
  static final Set<String> _firsts = {};

  static final List<Map<String, Object?>> _queue = [];
  static List<Map<String, Object?>> get pending => List.unmodifiable(_queue);
  static Timer? _timer;
  static AppLifecycleListener? _lifecycle;
  static bool _sending = false;

  /// Zuletzt gemeldeter Bildschirm (Ereignisse bekommen ihn mit).
  static String? currentScreen;

  /// Wohin gesendet wird. Austauschbar für Tests.
  static TelemetrySink sink = _supabaseSink;

  static Future<void> _supabaseSink(List<Map<String, Object?>> batch) async {
    final c = SupabaseService.client;
    if (c == null) return; // ohne Server im Build: nur lokal, nichts senden
    await c.rpc('track_events', params: {'p_events': batch});
  }

  /// Beim Start: Antwort laden. Geräte-ID nur, wenn zugestimmt wurde.
  static Future<void> init() async {
    final answer = await PreferencesStorage.loadJson(_keyConsent);
    _asked = answer is bool;
    _enabled = answer == true;
    // Bis 26.12.2026 lief die Messung ohne Frage: alte Kennung entfernen
    await PreferencesStorage.remove('telemetry_enabled_v1');
    if (!_enabled) return _forget();
    final id = await PreferencesStorage.loadJson(_keyInstall);
    if (id is String && id.length == 36) {
      _install = id;
    } else {
      await PreferencesStorage.saveJson(_keyInstall, _install);
    }
    final firsts = await PreferencesStorage.loadJson(_keyFirsts);
    if (firsts is List) _firsts.addAll(firsts.whereType<String>());
    _start();
  }

  static Future<void> _forget() async {
    _queue.clear();
    _firsts.clear();
    _install = _uuid.v4();
    await PreferencesStorage.remove(_keyInstall);
    await PreferencesStorage.remove(_keyFirsts);
  }

  static void _start() {
    _timer ??= Timer.periodic(const Duration(seconds: 15), (_) => unawaited(flush()));
    _lifecycle ??= AppLifecycleListener(
      onHide: () => unawaited(flush()),
      onPause: () => unawaited(flush()),
    );
  }

  static Future<void> setEnabled(bool on) async {
    _asked = true;
    _enabled = on;
    await PreferencesStorage.saveJson(_keyConsent, on);
    if (!on) return _forget();
    await PreferencesStorage.saveJson(_keyInstall, _install);
    _start();
  }

  /// Ein Ereignis. [props]: nur kleine Werte (Zahlen, kurze Codes), kein Freitext.
  static void track(String name, {String? screen, Map<String, Object?> props = const {}}) {
    if (!_enabled) return;
    assert(RegExp(r'^[a-z][a-z0-9_]{1,39}$').hasMatch(name), 'Ereignisname: $name');
    _queue.add({
      'install_id': _install,
      'session_id': session,
      'at': DateTime.now().toUtc().toIso8601String(),
      'name': name,
      'screen': screen ?? currentScreen,
      'props': props,
      'app_version': AppVersion.sha,
      'platform': _platform,
    });
    if (_queue.length > 200) _queue.removeRange(0, _queue.length - 200);
    if (_queue.length >= 20) unawaited(flush());
  }

  /// Bildschirm gewechselt. Gleicher Bildschirm zweimal zählt einmal.
  static void screen(String name) {
    if (name == currentScreen) return;
    currentScreen = name;
    track('screen_view', screen: name);
  }

  /// Nur beim ersten Mal auf diesem Gerät ("first_item_added").
  static void first(String name, {Map<String, Object?> props = const {}}) {
    if (!_enabled || _firsts.contains(name)) return;
    _firsts.add(name);
    unawaited(PreferencesStorage.saveJson(_keyFirsts, _firsts.toList()));
    track(name, props: props);
  }

  static Future<void> flush() async {
    if (_sending || _queue.isEmpty || !_enabled) return;
    _sending = true;
    final batch = _queue.take(50).toList();
    try {
      await sink(batch);
      _queue.removeRange(0, batch.length);
    } catch (e) {
      debugPrint('Telemetry: $e'); // später erneut
    } finally {
      _sending = false;
    }
  }

  static String get _platform {
    final os = defaultTargetPlatform.name.toLowerCase();
    return kIsWeb ? 'web-$os' : os;
  }

  /// Für MaterialApp.navigatorObservers: Beim Zurückgehen gilt wieder der
  /// Bildschirm von vorher (sonst stimmen die Pfade im Sankey nicht).
  static final NavigatorObserver observer = _TelemetryObserver();

  @visibleForTesting
  static void resetForTest() {
    _queue.clear();
    _firsts.clear();
    _enabled = true;
    _asked = true;
    currentScreen = null;
    sink = _supabaseSink;
  }
}

class _TelemetryObserver extends NavigatorObserver {
  final Map<Route<dynamic>, String?> _before = {};

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _before[route] = Telemetry.currentScreen;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _restore(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => _restore(route);

  void _restore(Route<dynamic> route) {
    final prev = _before.remove(route);
    if (prev != null) Telemetry.screen(prev);
  }
}
