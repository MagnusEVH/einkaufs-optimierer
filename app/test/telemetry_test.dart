// Nutzungsdaten: Warteschlange, Bildschirmwechsel, "erstes Mal", Abschalten,
// Senden in Stapeln. Startbildschirm mit Wappen und Trichter-Ereignissen.

import 'package:einkaufs_optimierer/core/services/preferences_storage.dart';
import 'package:einkaufs_optimierer/core/services/supabase_service.dart';
import 'package:einkaufs_optimierer/core/services/telemetry.dart';
import 'package:einkaufs_optimierer/features/account/auth_flow.dart';
import 'package:einkaufs_optimierer/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<String> names() => Telemetry.pending.map((e) => e['name'] as String).toList();

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Telemetry.resetForTest();
  });

  test('Bildschirm zählt einmal, Ereignisse tragen ihn mit', () {
    Telemetry.screen('liste');
    Telemetry.screen('liste');
    Telemetry.track('item_added');
    expect(names(), ['screen_view', 'item_added']);
    expect(Telemetry.pending.last['screen'], 'liste');
    expect(Telemetry.pending.first['install_id'], hasLength(36));
    expect(Telemetry.pending.first['session_id'], Telemetry.session);
  });

  test('"Erstes Mal" nur einmal pro Gerät', () {
    Telemetry.first('first_item_added');
    Telemetry.first('first_item_added');
    expect(names(), ['first_item_added']);
  });

  test('Abgeschaltet: nichts gesammelt, Warteschlange geleert', () async {
    Telemetry.track('a_b');
    await Telemetry.setEnabled(false);
    Telemetry.track('c_d');
    expect(Telemetry.pending, isEmpty);
    await Telemetry.setEnabled(true);
  });

  test('Ohne Antwort: nichts sammeln, keine Geräte-ID, alte Kennung weg', () async {
    SharedPreferences.setMockInitialValues({'telemetry_install_id_v1': '"alt"', 'telemetry_enabled_v1': 'true'});
    PreferencesStorage.simulateReload();
    await Telemetry.init();
    Telemetry.track('a_b');
    expect(Telemetry.needsDecision, isTrue);
    expect(Telemetry.pending, isEmpty);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);

    await Telemetry.setEnabled(true);
    Telemetry.track('a_b');
    expect(names(), ['a_b']);
    expect((await SharedPreferences.getInstance()).getKeys(), contains('telemetry_install_id_v1'));

    await Telemetry.setEnabled(false);
    expect(Telemetry.needsDecision, isFalse, reason: 'nicht noch einmal fragen');
    expect((await SharedPreferences.getInstance()).getKeys(), {'telemetry_consent_v1'});
  });

  test('Senden in Stapeln bis 50; bei Fehler bleibt alles liegen', () async {
    final sent = <int>[];
    var fail = true;
    Telemetry.sink = (batch) async {
      if (fail) throw Exception('offline');
      sent.add(batch.length);
    };
    for (var i = 0; i < 19; i++) {
      Telemetry.track('e_x');
    }
    await Telemetry.flush();
    expect(Telemetry.pending.length, 19, reason: 'offline: nichts verloren');
    fail = false;
    for (var i = 0; i < 40; i++) {
      Telemetry.track('e_y');
    }
    for (var i = 0; i < 3 && Telemetry.pending.isNotEmpty; i++) {
      await Telemetry.flush();
    }
    // ab 20 wird schon zwischendurch gesendet, höchstens 50 pro Stapel
    expect(sent.fold<int>(0, (a, b) => a + b), 59);
    expect(sent.every((n) => n <= 50), isTrue);
    expect(Telemetry.pending, isEmpty);
  });

  test('Registrierung zählt Schritte und Ergebnis, ohne E-Mail', () async {
    final flow = AuthFlow(api: _OkApi(), start: AuthStep.signUp);
    await flow.signUp('a@b.de', 'geheim123', 'CODE');
    await flow.verifySignup('123456');
    expect(names(), [
      'screen_view', // konto_registrieren
      'signup_submitted',
      'signup_ok',
      'screen_view', // konto_code
      'signup_verify_ok',
      'first_account_confirmed',
    ]);
    expect(Telemetry.pending.map((e) => e['screen']).toSet(), containsAll(['konto_registrieren', 'konto_code']));
    expect(Telemetry.pending.toString(), isNot(contains('a@b.de')));
  });

  testWidgets('Startbildschirm: Wappen mittig, ohne Server direkt zur Liste', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await SupabaseService.initialize(supabaseUrl: '', supabaseKey: '');
    await tester.pumpWidget(const ProviderScope(child: EinkaufsOptimiererApp(showOnboarding: true)));
    await tester.pumpAndSettle();
    final crest = tester.getCenter(find.byKey(const Key('start_crest')));
    expect(crest.dx, closeTo(195, 1), reason: 'waagerecht mittig');
    expect(Telemetry.pending.any((e) => e['name'] == 'screen_view' && e['screen'] == 'start'), isTrue);
    await tester.tap(find.byKey(const Key('start_guest')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50))); // Speichern
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(names(), containsAll(['start_guest_tap', 'start_done']));
    expect(find.byKey(const Key('start_crest')), findsNothing);
  });

  testWidgets('Startbildschirm: Wappen wie im Ladebildschirm, kleine iPhones ohne Überlauf', (tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    await tester.pumpWidget(const ProviderScope(child: EinkaufsOptimiererApp(showOnboarding: true)));
    await tester.pumpAndSettle();
    final r = tester.getRect(find.byKey(const Key('start_crest')));
    final h = (844 * 0.24).clamp(140.0, 210.0);
    expect(r.height, closeTo(h, 1), reason: '24 % der Höhe, wie clamp(140px, 24vh, 210px)');
    expect(r.top, closeTo((844 - h) / 3, 2), reason: 'wie top: calc((100vh - h) / 3) in index.html');

    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(375 * 2, 667 * 2);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'kein Überlauf, notfalls scrollt es');
    expect(tester.getRect(find.byKey(const Key('start_crest'))).top, lessThan(667 / 2));
  });
}

class _OkApi extends AccountApi {
  bool signedIn = false;
  @override
  bool get isSignedIn => signedIn;
  @override
  Stream<Object?> get changes => const Stream.empty();
  @override
  Future<void> signUp(String email, String password, String? inviteCode, {String? username}) async {}
  @override
  Future<void> confirmSignUp(String email, String code) async => signedIn = true;
}
