// Konto (Stufe 3a): Abläufe der Oberfläche gegen einen Fake-Server,
// Fehlertexte und Verhalten ohne Server im Build.

import 'dart:async';

import 'package:einkaufs_optimierer/core/services/supabase_service.dart';
import 'package:einkaufs_optimierer/features/account/account_screen.dart';
import 'package:einkaufs_optimierer/features/account/auth_flow.dart';
import 'package:einkaufs_optimierer/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeApi extends AccountApi {
  final calls = <String>[];
  final _changes = StreamController<Object?>.broadcast();
  bool signedIn = false;
  AccountException? failNext;

  @override
  bool get isSignedIn => signedIn;
  @override
  String? get email => signedIn ? 'test@example.com' : null;
  @override
  Stream<Object?> get changes => _changes.stream;

  Future<void> _do(String call, {bool signIn = false}) async {
    calls.add(call);
    final f = failNext;
    failNext = null;
    if (f != null) throw f;
    if (signIn) {
      signedIn = true;
      _changes.add(null);
    }
  }

  @override
  Future<void> signIn(String email, String password) => _do('signIn $email', signIn: true);
  /// Server mit ausgeschalteter E-Mail-Bestätigung: Registrieren meldet gleich an.
  bool signUpSignsIn = false;

  /// Gültige Codes und ihr Haushalt
  final invites = <String, InviteInfo>{'ABCD-EF12-3456-7890': const InviteInfo(household: 'Familie')};

  @override
  Future<InviteInfo?> checkInvite(String code) async {
    calls.add('check $code');
    return invites[code];
  }

  @override
  Future<void> signUp(String email, String password, String? inviteCode) =>
      _do('signUp $email ${inviteCode ?? ''}', signIn: signUpSignsIn);
  @override
  Future<void> confirmSignUp(String email, String code) => _do('confirm $email $code', signIn: true);
  @override
  Future<void> resendSignUpCode(String email) => _do('resend $email');
  @override
  Future<void> requestPasswordReset(String email) => _do('forgot $email');
  @override
  Future<void> resetPassword(String email, String code, String password) => _do('reset $email $code', signIn: true);
  @override
  Future<void> signOut() async {
    calls.add('signOut');
    signedIn = false;
    _changes.add(null);
  }
}

void main() {
  Future<FakeApi> open(WidgetTester tester) async {
    final api = FakeApi();
    await tester.pumpWidget(MaterialApp(home: AccountScreen(api: api)));
    return api;
  }

  Future<void> type(WidgetTester tester, String key, String text) =>
      tester.enterText(find.byKey(Key(key)), text);

  Future<void> submit(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('account_submit')));
    await tester.pumpAndSettle();
  }

  testWidgets('Registrieren mit Code, dann Mail-Code bestätigen = angemeldet', (tester) async {
    final api = await open(tester);
    await tester.tap(find.text('Neu hier? Registrieren'));
    await tester.pumpAndSettle();
    await type(tester, 'account_email', ' Eltern@Example.com ');
    await type(tester, 'account_password', 'geheim123');
    await type(tester, 'account_invite', 'ABCD-EF12-3456-7890');
    await submit(tester);
    expect(api.calls.last, startsWith('signUp'));
    expect(api.calls.last, contains('ABCD-EF12-3456-7890'));
    expect(find.textContaining('Code an eltern@example.com'), findsOneWidget);

    await type(tester, 'account_code', '12345');
    await submit(tester);
    expect(find.text('Bitte den Code aus der Mail eingeben (nur Ziffern).'), findsOneWidget);

    await type(tester, 'account_code', '123456');
    await submit(tester);
    expect(api.calls.last, contains('confirm'));
    expect(find.text('Angemeldet als'), findsOneWidget);
    expect(find.text('test@example.com'), findsOneWidget);
  });

  testWidgets('Einladungslink: Code steht drin und gilt, nur E-Mail und Passwort, sofort angemeldet', (tester) async {
    final api = FakeApi()..signUpSignsIn = true;
    await tester.pumpWidget(
        MaterialApp(home: AccountScreen(api: api, start: AuthStep.signUp, inviteCode: 'abcd-ef12-3456-7890')));
    await tester.pumpAndSettle();
    expect(api.calls, ['check ABCD-EF12-3456-7890']);
    expect(find.byKey(const Key('account_invite_ok')), findsOneWidget);
    expect(find.textContaining('„Familie“'), findsOneWidget);
    expect(find.byKey(const Key('account_invite')), findsNothing, reason: 'Feld eingeklappt');
    await type(tester, 'account_email', 'neu@example.com');
    await type(tester, 'account_password', 'geheim123');
    await submit(tester);
    expect(api.calls.last, 'signUp neu@example.com ABCD-EF12-3456-7890');
    expect(find.byKey(const Key('account_code')), findsNothing, reason: 'kein Mail-Code nötig');
    expect(find.text('Konto angelegt. Du bist jetzt in „Familie“.'), findsOneWidget);
    expect(find.text('Angemeldet als'), findsOneWidget);
  });

  testWidgets('Einladungscode wird beim Tippen geprüft, ungültig sperrt das Anlegen', (tester) async {
    final api = FakeApi();
    await tester.pumpWidget(MaterialApp(home: AccountScreen(api: api, start: AuthStep.signUp)));
    await type(tester, 'account_invite', 'ABCD');
    await tester.pump(const Duration(milliseconds: 400));
    expect(api.calls, isEmpty, reason: 'unvollständig: noch nicht fragen');
    await type(tester, 'account_invite', 'FFFF-FFFF-FFFF-FFFF');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(api.calls, ['check FFFF-FFFF-FFFF-FFFF']);
    expect(find.textContaining('Code gilt nicht'), findsOneWidget);
    await type(tester, 'account_email', 'neu@example.com');
    await type(tester, 'account_password', 'geheim123');
    await submit(tester);
    expect(api.calls.where((c) => c.startsWith('signUp')), isEmpty);
    expect(find.textContaining('Bitte um einen neuen Code'), findsOneWidget);

    await type(tester, 'account_invite', 'abcd ef12 3456 7890');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Einladung zu „Familie“'), findsOneWidget);
    expect(find.textContaining('Bitte um einen neuen Code'), findsNothing, reason: 'alter Fehler weg');
    await submit(tester);
    expect(api.calls.last, 'signUp neu@example.com ABCD-EF12-3456-7890');
    expect(find.byKey(const Key('account_code')), findsOneWidget, reason: 'Bestätigung an: Code aus der Mail');
  });

  test('Einladungslink lesen', () {
    expect(AuthLink.inviteCode(Uri.parse('https://x.io/app/?einladung=abcd-ef12-3456-7890')), 'ABCD-EF12-3456-7890');
    expect(AuthLink.inviteCode(Uri.parse('https://x.io/app/#/?einladung=ABCDEF1234567890')), 'ABCD-EF12-3456-7890');
    expect(AuthLink.inviteCode(Uri.parse('https://x.io/app/')), isNull);
    expect(AuthLink.inviteCode(Uri.parse('https://x.io/app/?einladung=')), isNull);
    expect(AuthLink.parse(Uri.parse('https://x.io/app/?einladung=ABCD')), isNull, reason: 'kein Mail-Link');
  });

  testWidgets('Passwort vergessen: Code anfordern, mit Code neues Passwort setzen', (tester) async {
    final api = await open(tester);
    await tester.tap(find.text('Passwort vergessen'));
    await tester.pumpAndSettle();
    await type(tester, 'account_email', 'a@b.de');
    await submit(tester);
    expect(api.calls.last, 'forgot a@b.de');
    await type(tester, 'account_code', '654321');
    await type(tester, 'account_password', 'kurz');
    await submit(tester);
    expect(find.text('Das Passwort braucht mindestens 8 Zeichen.'), findsOneWidget);
    await type(tester, 'account_password', 'lang-genug');
    await submit(tester);
    expect(api.calls.last, 'reset a@b.de 654321');
    expect(find.text('Angemeldet als'), findsOneWidget);
  });

  testWidgets('Fehler vom Server erscheinen als Text, Abmelden führt zurück', (tester) async {
    final api = await open(tester);
    await type(tester, 'account_email', 'a@b.de');
    await type(tester, 'account_password', 'falsch');
    api.failNext = const AccountException('E-Mail oder Passwort stimmt nicht.');
    await submit(tester);
    expect(find.text('E-Mail oder Passwort stimmt nicht.'), findsOneWidget);
    expect(api.signedIn, isFalse);

    await submit(tester);
    expect(api.signedIn, isTrue);
    await tester.tap(find.text('Abmelden'));
    await tester.pumpAndSettle();
    expect(api.calls.last, 'signOut');
    expect(find.byKey(const Key('account_submit')), findsOneWidget);
  });

  testWidgets('Ungültige E-Mail wird nicht abgeschickt', (tester) async {
    final api = await open(tester);
    await type(tester, 'account_email', 'keine-mail');
    await type(tester, 'account_password', 'x');
    await submit(tester);
    expect(api.calls, isEmpty);
    expect(find.text('Bitte eine gültige E-Mail-Adresse eingeben.'), findsOneWidget);
  });

  test('Fehlertexte auf Deutsch, Registrierung ohne Einladung verständlich', () {
    expect(describeAuthError('invalid_credentials', 'Invalid login credentials', '400'), 'E-Mail oder Passwort stimmt nicht.');
    expect(describeAuthError(null, 'Database error saving new user', '500'), contains('Einladungscode'));
    expect(describeAuthError('otp_expired', 'Token has expired or is invalid', '403'), contains('abgelaufen'));
    expect(describeAuthError(null, 'irgendwas', '429'), contains('Zu viele Versuche'));
  });

  test('Ohne Server im Build: lokal, nicht angemeldet, Konto-Aufrufe melden das', () async {
    await SupabaseService.initialize(supabaseUrl: '', supabaseKey: '');
    expect(SupabaseService.isDemoMode, isTrue);
    expect(SupabaseService.isSignedIn, isFalse);
    expect(SupabaseService.signIn('a@b.de', 'x'), throwsA(isA<AccountException>()));
    expect(await SupabaseService.needsReload(), isFalse);
  });

  testWidgets('Bestätigen ohne Code geht nicht weiter, Zurück und E-Mail ändern führen zur Registrierung', (tester) async {
    final api = await open(tester);
    await tester.tap(find.text('Neu hier? Registrieren'));
    await tester.pumpAndSettle();
    await type(tester, 'account_email', 'a@b.de');
    await type(tester, 'account_password', 'geheim123');
    await submit(tester);
    await submit(tester); // "Bestätigen" ohne Code
    expect(api.calls.where((c) => c.startsWith('confirm')), isEmpty);
    expect(find.textContaining('Code aus der Mail eingeben'), findsOneWidget);
    expect(find.textContaining('Neuen Code schicken (in'), findsOneWidget);
    await tester.tap(find.byKey(const Key('account_change_email')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('account_invite')), findsOneWidget);
  });

  testWidgets('Falsches Passwort: Knopf "Passwort vergessen?" führt mit E-Mail weiter', (tester) async {
    final api = await open(tester);
    await type(tester, 'account_email', 'a@b.de');
    await type(tester, 'account_password', 'falsch');
    api.failNext = const AccountException('E-Mail oder Passwort stimmt nicht.', kind: AuthErrorKind.invalidCredentials);
    await submit(tester);
    await tester.tap(find.byKey(const Key('account_action_forgotPassword')));
    await tester.pumpAndSettle();
    expect(find.text('Code schicken'), findsOneWidget);
    await submit(tester);
    expect(api.calls.last, 'forgot a@b.de');
    expect(find.byKey(const Key('account_code')), findsOneWidget);
  });

  testWidgets('Abgelaufener Mail-Link: Erklärung und neuer Code statt stiller Liste', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SupabaseService.launchUri = Uri.parse('https://x.io/app/#error=access_denied&error_code=otp_expired');
    addTearDown(() => SupabaseService.launchUri = null);
    await tester.pumpWidget(const ProviderScope(child: EinkaufsOptimiererApp(showOnboarding: true)));
    await tester.pumpAndSettle();
    expect(find.text('Link ungültig'), findsOneWidget);
    expect(find.textContaining('abgelaufen'), findsOneWidget);
    await submit(tester);
    expect(find.text('Code schicken'), findsOneWidget);
  });
  testWidgets('Neues Passwort nach dem Mail-Link', (tester) async {
    final api = _PwApi();
    await tester.pumpWidget(MaterialApp(home: NewPasswordScreen(api: api)));
    await tester.enterText(find.byKey(const Key('new_password')), 'kurz');
    await tester.tap(find.byKey(const Key('new_password_save')));
    await tester.pumpAndSettle();
    expect(api.saved, isNull);
    await tester.enterText(find.byKey(const Key('new_password')), 'lang-genug');
    await tester.tap(find.byKey(const Key('new_password_save')));
    await tester.pumpAndSettle();
    expect(api.saved, 'lang-genug');
    expect(find.textContaining('Gespeichert'), findsOneWidget);
  });

  testWidgets('Angemeldet: Passwort ändern mit E-Mail fürs Speichern im Schlüsselbund', (tester) async {
    final api = _PwApi()..signedIn = true;
    await tester.pumpWidget(MaterialApp(home: AccountScreen(api: api)));
    await tester.tap(find.byKey(const Key('account_change_password')));
    await tester.pumpAndSettle();
    expect(find.text('test@example.com'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('new_password')), 'neu-und-lang');
    await tester.tap(find.byKey(const Key('new_password_save')));
    await tester.pumpAndSettle();
    expect(api.saved, 'neu-und-lang');
  });
}

class _PwApi extends AccountApi {
  String? saved;
  bool signedIn = false;
  @override
  bool get isSignedIn => signedIn;
  @override
  String? get email => signedIn ? 'test@example.com' : null;
  @override
  Stream<Object?> get changes => const Stream.empty();
  @override
  Future<void> updatePassword(String password) async => saved = password;
}
