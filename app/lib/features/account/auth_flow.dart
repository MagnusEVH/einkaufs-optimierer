// app/lib/features/account/auth_flow.dart
//
// Ablauf für Anmelden, Registrieren und Passwort zurücksetzen, ohne Oberfläche.
//
// Registrieren: Die Mail enthält einen Bestätigungslink. Er öffnet die Seite
// web/bestaetigt/ ("Erfolgreich, Tab schließen"); die App merkt die
// Bestätigung selbst (Anmelden im Hintergrund) und macht weiter. Der Code aus
// der Mail geht weiter als Ersatz. Passwort zurücksetzen läuft per Code.
// Jeder Schritt hat einen nächsten Schritt und einen Weg zurück, jeder Fehler
// eine passende Aktion.

import 'dart:async';

import 'package:flutter/foundation.dart';
import '../../core/services/supabase_service.dart';
import '../../core/services/telemetry.dart';

/// Was der Ablauf vom Server braucht. Austauschbar für Tests.
class AccountApi {
  const AccountApi();
  bool get isSignedIn => SupabaseService.isSignedIn;
  String? get email => SupabaseService.currentUser?.email;
  Stream<Object?> get changes => SupabaseService.authChanges;
  Future<void> signIn(String email, String password) => SupabaseService.signIn(email, password);
  Future<void> signUp(String email, String password, String? inviteCode, {String? username}) =>
      SupabaseService.signUp(email, password, inviteCode: inviteCode, displayName: username);
  Future<void> confirmSignUp(String email, String code) => SupabaseService.confirmSignUp(email, code);
  Future<void> resendSignUpCode(String email) => SupabaseService.resendSignUpCode(email);
  Future<void> requestPasswordReset(String email) => SupabaseService.requestPasswordReset(email);
  Future<void> resetPassword(String email, String code, String password) =>
      SupabaseService.resetPassword(email, code, password);
  Future<void> updatePassword(String password) => SupabaseService.updatePassword(password);
  Future<void> signOut() => SupabaseService.signOut();
  Future<InviteInfo?> checkInvite(String code) => SupabaseService.checkInvitation(code);
}

enum AuthStep {
  signIn,
  signUp,

  /// Code aus der Bestätigungsmail eingeben
  verifySignup,

  /// E-Mail für "Passwort vergessen" eingeben
  forgot,

  /// Code aus der Mail und neues Passwort eingeben
  resetCode,

  /// Mail-Link war abgelaufen oder schon benutzt
  linkFailed,
}

/// Knopf, den die Oberfläche zu einem Fehler anbietet.
enum AuthAction { forgotPassword, goSignIn, resendCode, retry, haveCode }

/// Stand der Prüfung des Einladungscodes beim Registrieren.
enum InviteState { empty, checking, valid, invalid, unknown }

class AuthFlow extends ChangeNotifier {
  final AccountApi api;
  final DateTime Function() _now;

  /// Wartezeit zwischen zwei Mails an dieselbe Adresse (Supabase: 60 s).
  static const cooldown = Duration(seconds: 60);

  AuthFlow({this.api = const AccountApi(), DateTime Function()? now, AuthStep start = AuthStep.signIn})
      : _now = now ?? DateTime.now,
        _step = start {
    Telemetry.screen(screenName(start));
  }

  /// Bildschirmname fürs Dashboard (Pfade im Sankey): konto_registrieren usw.
  static String screenName(AuthStep s) => switch (s) {
        AuthStep.signIn => 'konto_anmelden',
        AuthStep.signUp => 'konto_registrieren',
        AuthStep.verifySignup => 'konto_code',
        AuthStep.forgot => 'konto_vergessen',
        AuthStep.resetCode => 'konto_neues_passwort',
        AuthStep.linkFailed => 'konto_link_ungueltig',
      };

  /// Art des letzten Fehlers (fürs Dashboard: warum brechen Leute ab?).
  AuthErrorKind? lastErrorKind;

  void _result(String name, bool ok, [Map<String, Object?> props = const {}]) => Telemetry.track(
        ok ? '${name}_ok' : '${name}_failed',
        props: {...props, if (!ok && lastErrorKind != null) 'kind': lastErrorKind!.name},
      );

  AuthStep _step;
  AuthStep get step => _step;

  String _email = '';
  String get email => _email;

  bool busy = false;
  String? error;
  List<AuthAction> actions = const [];
  String? info;

  DateTime? _resendAt;
  Future<void> Function()? _lastAction;

  /// Sekunden bis zur nächsten Mail (0 = jetzt möglich).
  int get resendIn {
    final at = _resendAt;
    if (at == null) return 0;
    final s = at.difference(_now()).inMilliseconds;
    return s <= 0 ? 0 : (s / 1000).ceil();
  }

  bool get canResend => resendIn == 0 && !busy;

  // ── Navigation ───────────────────────────────────────────────────────────

  void goTo(AuthStep step, {String? email, String? info}) {
    _step = step;
    Telemetry.screen(screenName(step));
    if (email != null) _email = normEmail(email);
    error = null;
    actions = const [];
    this.info = info;
    notifyListeners();
  }

  /// "Zurück": nie ins Leere, immer ein sinnvoller Schritt davor.
  void back() => goTo(switch (_step) {
        AuthStep.verifySignup => AuthStep.signUp,
        AuthStep.resetCode => AuthStep.forgot,
        _ => AuthStep.signIn,
      });

  bool get canGoBack => _step != AuthStep.signIn;

  // ── Aktionen ─────────────────────────────────────────────────────────────

  Future<bool> signIn(String email, String password) async {
    final problem = checkEmail(email) ?? (password.isEmpty ? 'Bitte das Passwort eingeben.' : null);
    if (problem != null) return _fail(problem);
    _email = normEmail(email);
    Telemetry.track('signin_submitted');
    final ok = await _run(() => api.signIn(_email, password), onError: (e) async {
      if (e.kind == AuthErrorKind.emailNotConfirmed) {
        // Noch nicht bestätigt: auf den Link warten, neue Mail schicken
        _password = password;
        goTo(AuthStep.verifySignup);
        await _send(() => api.resendSignUpCode(_email),
            info: 'Deine E-Mail ist noch nicht bestätigt. Wir haben dir eine neue Mail an $_email geschickt. '
                'Tippe dort auf den Link, danach geht es hier von selbst weiter.');
        return true;
      }
      if (e.kind == AuthErrorKind.invalidCredentials) actions = const [AuthAction.forgotPassword];
      return false;
    });
    _result('signin', ok && api.isSignedIn);
    return ok;
  }

  // ── Einladungscode ───────────────────────────────────────────────────────

  InviteState invite = InviteState.empty;

  /// Haushalt zum gültigen Code (nur bei [InviteState.valid]).
  InviteInfo? inviteInfo;
  String _inviteCode = '';

  static const inviteInvalidText = 'Dieser Einladungscode gilt nicht: vertippt, abgelaufen (7 Tage) oder schon '
      'benutzt. Bitte um einen neuen Code.';

  /// "abcd efgh-…" → "ABCD-EFGH-…". Leer bleibt leer.
  static String normCode(String c) {
    final raw = c.toUpperCase().replaceAll(RegExp(r'[^0-9A-Z]'), '');
    if (raw.length != 16) return c.trim().toUpperCase();
    return [for (var i = 0; i < 16; i += 4) raw.substring(i, i + 4)].join('-');
  }

  /// Hat der Code die Form XXXX-XXXX-XXXX-XXXX (Ziffern und A–F)?
  static bool codeComplete(String c) => RegExp(r'^[0-9A-F]{4}(-[0-9A-F]{4}){3}$').hasMatch(normCode(c));

  /// Prüft den Code beim Server, sobald er vollständig ist. Während des
  /// Tippens bleibt der Stand leer, damit nicht jeder Buchstabe rot wird.
  /// Netzfehler: [InviteState.unknown], Registrieren entscheidet dann der Server.
  Future<void> checkInvite(String code) async {
    final c = normCode(code);
    if (c == _inviteCode && invite != InviteState.empty && invite != InviteState.unknown) return;
    _inviteCode = c;
    inviteInfo = null;
    if (c.isEmpty) {
      invite = InviteState.empty;
    } else if (!codeComplete(c)) {
      // Länger als ein Code, aber trotzdem falsch: gleich sagen
      invite = c.replaceAll('-', '').length >= 16 ? InviteState.invalid : InviteState.empty;
    } else {
      invite = InviteState.checking;
      notifyListeners();
      InviteState result;
      InviteInfo? info;
      try {
        info = await api.checkInvite(c);
        result = info == null ? InviteState.invalid : InviteState.valid;
        Telemetry.track('invite_checked', props: {'valid': info != null});
      } on AccountException {
        result = InviteState.unknown;
      }
      if (_inviteCode != c) return; // inzwischen anderer Code eingegeben
      invite = result;
      inviteInfo = info;
    }
    if (invite != InviteState.invalid && error == inviteInvalidText) error = null;
    notifyListeners();
  }

  /// Legt das Konto an. Meldet der Server gleich an (E-Mail-Bestätigung im
  /// Dashboard aus), ist man fertig. Sonst kommt eine Mail mit Link (und Code).
  /// [username] ist Pflicht, wenn angegeben (die Oberfläche gibt ihn immer mit).
  Future<bool> signUp(String email, String password, String? inviteCode, {String? username}) async {
    final code = normCode(inviteCode ?? '');
    final withInvite = code.isNotEmpty;
    if (withInvite && invite != InviteState.valid && invite != InviteState.unknown) await checkInvite(code);
    if (withInvite && invite == InviteState.invalid) return _fail(inviteInvalidText);
    final problem =
        (username == null ? null : checkUsername(username)) ?? checkEmail(email) ?? checkPassword(password);
    if (problem != null) return _fail(problem);
    _email = normEmail(email);
    _password = password;
    Telemetry.track('signup_submitted', props: {'invite': withInvite, if (withInvite) 'kind': inviteKind});
    final ok = await _run(() => api.signUp(_email, password, withInvite ? code : null, username: username?.trim()),
        onError: (e) async {
      if (e.kind == AuthErrorKind.userExists) {
        actions = const [AuthAction.goSignIn, AuthAction.forgotPassword];
      }
      if (e.kind == AuthErrorKind.notInvited && withInvite) {
        invite = InviteState.invalid;
        error = inviteInvalidText;
      }
      return false;
    });
    final instant = ok && api.isSignedIn;
    _result('signup', ok, {'invite': withInvite, if (ok) 'instant': instant});
    if (instant) {
      _password = null;
      Telemetry.first('first_account_confirmed');
    } else if (ok) {
      _startCooldown();
      goTo(AuthStep.verifySignup,
          info: 'Fast geschafft: Wir haben dir eine Mail an $_email geschickt. Tippe dort auf den Link. '
              'Danach geht es hier von selbst weiter.');
    }
    return ok;
  }

  /// Art der geprüften Einladung fürs Dashboard: app, group oder unknown.
  String get inviteKind => inviteInfo == null ? 'unknown' : (inviteInfo!.isApp ? 'app' : 'group');

  /// Passwort nur im Speicher, solange auf den Bestätigungslink gewartet wird.
  String? _password;

  /// Kann die App selbst merken, dass der Link angetippt wurde?
  bool get canAutoConfirm => _password != null;

  /// Wurde der Link aus der Mail angetippt? Versucht still anzumelden.
  /// true = bestätigt und angemeldet. [manual]: Knopf "Ich habe bestätigt",
  /// dann mit Hinweis, falls noch nicht.
  Future<bool> checkConfirmed({bool manual = false}) async {
    final pw = _password;
    if (pw == null || busy || _step != AuthStep.verifySignup) return false;
    try {
      await api.signIn(_email, pw);
    } on AccountException catch (e) {
      if (manual) {
        info = e.kind == AuthErrorKind.emailNotConfirmed
            ? 'Noch nicht bestätigt. Tippe in der Mail an $_email auf den Link. Keine Mail? Schau im Spam-Ordner nach.'
            : e.message;
        notifyListeners();
      }
      return false;
    }
    _password = null;
    Telemetry.track('signup_verify_ok', props: {'via': 'link'});
    Telemetry.first('first_account_confirmed');
    notifyListeners();
    return true;
  }


  Future<bool> verifySignup(String code) async {
    final problem = checkCode(code);
    if (problem != null) return _fail(problem);
    final ok = await _run(() => api.confirmSignUp(_email, code.trim()), onError: _codeError);
    _result('signup_verify', ok, {'via': 'code'});
    if (ok) {
      _password = null;
      Telemetry.first('first_account_confirmed');
    }
    return ok;
  }

  Future<bool> requestReset(String email) async {
    final problem = checkEmail(email);
    if (problem != null) return _fail(problem);
    _email = normEmail(email);
    final ok = await _send(() => api.requestPasswordReset(_email));
    _result('reset_request', ok);
    if (ok) {
      goTo(AuthStep.resetCode,
          info: 'Falls es ein Konto mit $_email gibt, ist ein Code unterwegs. '
              'Gib ihn hier ein und wähle ein neues Passwort.');
    } else if (actions.isEmpty) {
      actions = const [AuthAction.haveCode];
      notifyListeners();
    }
    return ok;
  }

  Future<bool> resetWithCode(String code, String password) async {
    final problem = checkCode(code) ?? checkPassword(password);
    if (problem != null) return _fail(problem);
    final ok = await _run(() => api.resetPassword(_email, code.trim(), password), onError: _codeError);
    _result('reset', ok);
    return ok;
  }

  /// Neuen Code schicken, passend zum Schritt.
  Future<bool> resend() async {
    if (!canResend) return false;
    final ok = await _send(_step == AuthStep.verifySignup
        ? () => api.resendSignUpCode(_email)
        : () => api.requestPasswordReset(_email));
    if (ok) {
      Telemetry.track('code_resent', props: {'step': _step.name});
      error = null;
      actions = const [];
      info = 'Neuer Code an $_email ist unterwegs. Der alte gilt nicht mehr.';
      notifyListeners();
    }
    return ok;
  }

  /// Letzte Aktion nach einem Netzfehler wiederholen.
  Future<void> retry() async {
    final a = _lastAction;
    if (a != null) await a();
  }

  /// Knopf zu einem Fehler ausführen.
  Future<void> perform(AuthAction action) async {
    switch (action) {
      case AuthAction.forgotPassword:
        goTo(AuthStep.forgot);
      case AuthAction.goSignIn:
        goTo(AuthStep.signIn);
      case AuthAction.resendCode:
        await resend();
      case AuthAction.retry:
        await retry();
      case AuthAction.haveCode:
        goTo(AuthStep.resetCode, info: 'Gib den Code aus der letzten Mail ein und wähle ein neues Passwort.');
    }
  }

  // ── Intern ───────────────────────────────────────────────────────────────

  Future<bool> _codeError(AccountException e) async {
    if (e.kind == AuthErrorKind.codeInvalid) actions = const [AuthAction.resendCode];
    return false;
  }

  /// Schickt eine Mail und startet die Wartezeit.
  Future<bool> _send(Future<void> Function() call, {String? info}) async {
    final ok = await _run(call);
    if (ok) {
      _startCooldown();
      if (info != null) {
        this.info = info;
        notifyListeners();
      }
    }
    return ok;
  }

  void _startCooldown([Duration? d]) => _resendAt = _now().add(d ?? cooldown);

  bool _fail(String message) {
    error = message;
    actions = const [];
    notifyListeners();
    return false;
  }

  /// Führt [call] aus. Bei einem Fehler entscheidet [onError], ob es trotzdem
  /// weitergeht (true). Netzfehler bieten immer "Erneut versuchen".
  Future<bool> _run(Future<void> Function() call, {Future<bool> Function(AccountException e)? onError}) async {
    if (busy) return false;
    busy = true;
    error = null;
    actions = const [];
    notifyListeners();
    AccountException? err;
    try {
      await call();
      _lastAction = null;
    } on AccountException catch (e) {
      err = e;
      lastErrorKind = e.kind;
      error = e.message;
      if (e.kind == AuthErrorKind.rateLimit) {
        _startCooldown(e.retryAfter ?? cooldown);
        if (e.retryAfter == null) {
          error = 'Gerade gehen keine Mails mehr raus (Grenze pro Stunde erreicht). '
              'Bitte später noch einmal. Hast du schon einen Code, kannst du ihn eingeben.';
        }
      }
      if (e.kind == AuthErrorKind.network) {
        _lastAction = () => _run(call, onError: onError);
        actions = const [AuthAction.retry];
      }
    } finally {
      busy = false;
      notifyListeners();
    }
    if (err == null) return true;
    final go = await (onError?.call(err) ?? Future.value(false));
    notifyListeners();
    return go;
  }

  // ── Prüfungen (auch für die Oberfläche) ──────────────────────────────────

  static String normEmail(String e) => e.trim().toLowerCase();

  static String? checkEmail(String email) {
    final e = email.trim();
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e) ? null : 'Bitte eine gültige E-Mail-Adresse eingeben.';
  }

  /// Benutzername: 2 bis 30 Zeichen. Darf es mehrfach geben (die E-Mail
  /// unterscheidet die Konten).
  static String? checkUsername(String n) {
    final t = n.trim();
    if (t.length < 2) return 'Bitte einen Benutzernamen wählen (mindestens 2 Zeichen).';
    if (t.length > 30) return 'Der Benutzername darf höchstens 30 Zeichen haben.';
    return null;
  }

  static String? checkPassword(String p) => p.length < 8 ? 'Das Passwort braucht mindestens 8 Zeichen.' : null;

  /// Supabase-Codes haben 6 bis 10 Ziffern (Einstellung im Dashboard).
  static String? checkCode(String c) =>
      RegExp(r'^\d{6,10}$').hasMatch(c.trim()) ? null : 'Bitte den Code aus der Mail eingeben (nur Ziffern).';
}

/// Was ein Mail-Link beim Öffnen der App mitbringt.
enum AuthLinkKind { recovery, signup, failed }

@immutable
class AuthLink {
  final AuthLinkKind kind;
  final String? message;
  const AuthLink(this.kind, [this.message]);

  /// Einladungslink: `…/einkaufs-optimierer/?einladung=XXXX-XXXX-XXXX-XXXX`.
  /// Liefert den Code oder null.
  static String? inviteCode(Uri u) {
    var c = u.queryParameters['einladung'];
    if (c == null && u.fragment.contains('einladung=')) {
      try {
        final f = u.fragment;
        c = Uri.splitQueryString(f.substring(f.indexOf('?') + 1).replaceFirst(RegExp(r'^/'), ''))['einladung'];
      } catch (_) {}
    }
    if (c == null || c.trim().isEmpty) return null;
    return AuthFlow.normCode(c);
  }

  /// Liest die Adresse, mit der die App geöffnet wurde. null = kein Mail-Link.
  /// Supabase hängt `#access_token=…&type=recovery` an, bei Fehlern
  /// `#error=…&error_code=otp_expired&error_description=…`.
  static AuthLink? parse(Uri u) {
    final p = <String, String>{...u.queryParameters};
    var f = u.fragment;
    if (f.startsWith('/')) f = f.substring(1); // Hash-Routing: "#/…"
    if (f.contains('=')) {
      try {
        p.addAll(Uri.splitQueryString(f.contains('?') ? f.substring(f.indexOf('?') + 1) : f));
      } catch (_) {}
    }
    if (p.containsKey('error') || p.containsKey('error_code')) {
      final code = p['error_code'];
      return AuthLink(
        AuthLinkKind.failed,
        code == 'otp_expired'
            ? 'Der Link aus der Mail ist abgelaufen oder wurde schon benutzt.'
            : 'Der Link aus der Mail hat nicht funktioniert.',
      );
    }
    if (!p.containsKey('access_token') && !p.containsKey('token_hash') && !p.containsKey('code')) return null;
    return switch (p['type']) {
      'recovery' => const AuthLink(AuthLinkKind.recovery),
      'signup' || 'email' || 'invite' => const AuthLink(AuthLinkKind.signup),
      _ => null,
    };
  }
}
