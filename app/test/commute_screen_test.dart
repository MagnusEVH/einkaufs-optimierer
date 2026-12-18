// Gate G6: Wahl Von hier / Zur Arbeit / Nach Hause, Stopps 1–3, Hinweis ohne Orte.
import 'package:einkaufs_optimierer/core/services/my_places_service.dart';
import 'package:einkaufs_optimierer/core/services/optimizer_service.dart';
import 'package:einkaufs_optimierer/core/services/location_service.dart';
import 'package:einkaufs_optimierer/core/services/route_service.dart';
import 'package:einkaufs_optimierer/core/models/store.dart';
import 'package:einkaufs_optimierer/core/models/user_preferences.dart';
import 'package:einkaufs_optimierer/features/optimizer/optimizer_screen.dart' show nextDeparture;
import 'package:einkaufs_optimierer/features/optimizer/trip_mode_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException;
import 'package:shared_preferences/shared_preferences.dart';

Widget _host(TripMode mode, {int stops = 2, void Function(TripMode)? onMode, void Function(int)? onStops}) => MaterialApp(
      home: Scaffold(
        body: TripModePanel(
          mode: mode,
          stops: stops,
          departure: const TimeOfDay(hour: 17, minute: 30),
          onModeChanged: onMode ?? (_) {},
          onStopsChanged: onStops ?? (_) {},
          onDepartureChanged: (_) {},
        ),
      ),
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    MyPlacesService.reset();
  });

  testWidgets('drei Arten und Stopps 1–3 wählbar', (tester) async {
    TripMode? mode;
    int? stops;
    await tester.pumpWidget(_host(TripMode.here, onMode: (m) => mode = m, onStops: (n) => stops = n));
    expect(find.text('Von hier'), findsOneWidget);
    expect(find.text('Zur Arbeit'), findsOneWidget);
    expect(find.text('Nach Hause'), findsOneWidget);
    await tester.tap(find.text('Zur Arbeit'));
    expect(mode, TripMode.toWork);
    await tester.tap(find.text('3'));
    expect(stops, 3);
    // "Von hier" braucht keine Orte
    expect(find.text('Zuhause und Arbeit festlegen'), findsNothing);
  });

  testWidgets('Arbeitsweg ohne Orte: Hinweis statt Fehler', (tester) async {
    await tester.pumpWidget(_host(TripMode.toWork));
    expect(find.text('Zuhause und Arbeit festlegen'), findsOneWidget);
  });

  testWidgets('mit Orten: Strecke und Abfahrt sichtbar, Rückweg umgekehrt', (tester) async {
    await MyPlacesService.setHome(const Place(label: 'Bingen, RP', latitude: 49.96, longitude: 7.9));
    await MyPlacesService.setWork(const Place(label: 'Mainz, RP', latitude: 50.0, longitude: 8.27));
    await tester.pumpWidget(_host(TripMode.toWork));
    expect(find.text('Bingen → Mainz'), findsOneWidget);
    expect(find.textContaining('Los'), findsOneWidget);
    await tester.pumpWidget(_host(TripMode.toHome));
    expect(find.text('Mainz → Bingen'), findsOneWidget);
  });

  test('Abfahrt: vorbei = morgen, sonst heute; 24-Stunden-Format', () {
    final now = DateTime(2026, 11, 29, 20, 0);
    expect(nextDeparture(const TimeOfDay(hour: 7, minute: 30), now), DateTime(2026, 11, 30, 7, 30));
    expect(nextDeparture(const TimeOfDay(hour: 21, minute: 0), now), DateTime(2026, 11, 29, 21, 0));
    expect(nextDeparture(const TimeOfDay(hour: 19, minute: 45), now), DateTime(2026, 11, 29, 19, 45), reason: 'gerade eben');
    expect(hhmm(const TimeOfDay(hour: 7, minute: 5)), '07:05');
  });

  test('Wegplaner Tageslimit (429): Schätzung mit Hinweis, danach wieder zurückgesetzt', () async {
    const from = UserLocation(latitude: 50.0, longitude: 7.0);
    const to = UserLocation(latitude: 50.0, longitude: 7.2);
    const s = Store(id: 'x', chain: SupermarketChain.lidl, name: 'x', address: '', latitude: 50.0, longitude: 7.1);
    const prefs = UserPreferences(searchRadiusMeters: 5000);
    RouteService.clearCache();

    final limited = await RouteService.commuteFrame(
      from: from,
      to: to,
      preferences: prefs,
      stores: const [s],
      fetchMatrix: (_, __) async => throw const FunctionException(status: 429, details: {'error': 'daily limit', 'scope': 'user'}),
    );
    expect(limited.usesEstimate, isTrue);
    expect(RouteService.limitNotice, contains('Dein Tageslimit'));

    await RouteService.commuteFrame(
      from: from,
      to: to,
      preferences: prefs,
      stores: const [s],
      fetchMatrix: (_, __) async => throw const FunctionException(status: 429, details: {'scope': 'total'}),
    );
    expect(RouteService.limitNotice, contains('für alle ausgeschöpft'));

    // Anderer Fehler: Schätzung ohne Limit-Hinweis
    await RouteService.commuteFrame(
      from: from,
      to: to,
      preferences: prefs,
      stores: const [s],
      fetchMatrix: (_, __) async => throw const FunctionException(status: 503),
    );
    expect(RouteService.limitNotice, isNull);
  });

  test('Wegplaner ohne Server: Schätzung; mit Matrix: Straßenwerte', () async {
    const from = UserLocation(latitude: 50.0, longitude: 7.0);
    const to = UserLocation(latitude: 50.0, longitude: 7.2);
    const s = Store(id: 'x', chain: SupermarketChain.lidl, name: 'x', address: '', latitude: 50.0, longitude: 7.1);
    const prefs = UserPreferences(searchRadiusMeters: 5000);
    final est = await RouteService.commuteFrame(from: from, to: to, preferences: prefs, stores: const [s]);
    expect(est.usesEstimate, isTrue);

    final road = await RouteService.commuteFrame(
      from: from,
      to: to,
      preferences: prefs,
      stores: const [s],
      fetchMatrix: (points, profile) async {
        expect(points.length, 3, reason: 'Start, Ziel, ein Markt');
        expect(profile, 'car');
        return {
          'distances': [
            [0, 15000, 8000],
            [15000, 0, 8000],
            [8000, 8000, 0],
          ],
        };
      },
    );
    expect(road.usesEstimate, isFalse);
    expect(road.directMeters, 15000);
    expect(road.dist(50.0, 7.0, 50.0, 7.1), 8000);

    // Fehler beim Server: wieder Schätzung, kein Absturz
    final broken = await RouteService.commuteFrame(
      from: from,
      to: to,
      preferences: prefs,
      stores: const [s],
      fetchMatrix: (_, __) async => throw Exception('offline'),
    );
    expect(broken.usesEstimate, isTrue);

    // Kaputte Werte in der Matrix: kein Absturz, Strecke gilt als unbekannt
    final odd = await RouteService.commuteFrame(
      from: from,
      to: to,
      preferences: prefs,
      stores: const [s],
      fetchMatrix: (_, __) async => {
        'distances': [
          [0, 'x', null],
          [15000, 0, 8000],
          [8000, 8000, 0],
        ],
      },
    );
    expect(odd.roadDistance!(50.0, 7.0, 50.0, 7.2), isNull);
    expect(odd.roadDistance!(50.0, 7.0, 50.0, 7.1), isNull);
    expect(odd.roadDistance!(50.0, 7.2, 50.0, 7.0), 15000);
    expect(OptimizerService.haversineMeters(50, 7, 50, 7.2), greaterThan(14000));
  });
}
