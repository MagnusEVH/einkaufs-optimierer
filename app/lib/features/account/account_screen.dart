// app/lib/features/account/account_screen.dart
//
// Konto: Anmelden, Registrieren (mit Einladungscode), E-Mail bestätigen und
// Passwort zurücksetzen per Code aus der Mail, Abmelden. Die Logik steckt in
// [AuthFlow]; hier nur die Oberfläche. Konto löschen liegt im Profil.

import '../../core/services/telemetry.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/services/supabase_service.dart';
import '../../core/theme/app_theme.dart';
import 'auth_flow.dart';

export 'auth_flow.dart' show AccountApi, AuthStep;

class AccountScreen extends StatefulWidget {
  final AccountApi api;
  final AuthStep start;

  /// Hinweis beim Öffnen, z. B. "Link abgelaufen".
  final String? startMessage;

  /// Code aus dem Einladungslink: steht schon im Feld und wird gleich geprüft.
  final String? inviteCode;
  const AccountScreen(
      {super.key, this.api = const AccountApi(), this.start = AuthStep.signIn, this.startMessage, this.inviteCode});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> with WidgetsBindingObserver {
  late final AuthFlow flow = AuthFlow(api: widget.api, start: widget.start);
  final _username = TextEditingController();
  final _email = TextEditingController();

  /// Warten auf den Bestätigungslink: alle 15 s still nachsehen (höchstens
  /// 10 Minuten, Supabase drosselt Anmeldungen) und beim Zurückkehren in die App.
  Timer? _confirmPoll;
  int _polls = 0;
  bool _showCodeEntry = false;
  final _password = TextEditingController();
  final _invite = TextEditingController();
  final _code = TextEditingController();
  bool _showPassword = false;
  Timer? _inviteDebounce;

  /// Code kam per Link: Feld eingeklappt, solange er gilt ("Anderen Code" klappt es auf).
  bool _inviteFromLink = false;
  String? _doneMessage;
  StreamSubscription<Object?>? _sub;
  Timer? _tick;

  AccountApi get api => widget.api;

  @override
  void initState() {
    super.initState();
    if (widget.startMessage != null) flow.error = widget.startMessage;
    final code = widget.inviteCode;
    if (code != null && code.isNotEmpty) {
      _invite.text = code;
      _inviteFromLink = true;
      unawaited(flow.checkInvite(code));
    }
    flow.addListener(_onFlow);
    WidgetsBinding.instance.addObserver(this);
    _sub = api.changes.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _tick?.cancel();
    _inviteDebounce?.cancel();
    _confirmPoll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    flow.removeListener(_onFlow);
    flow.dispose();
    for (final c in [_username, _email, _password, _invite, _code]) {
      c.dispose();
    }
    super.dispose();
  }

  void _onFlow() {
    if (!mounted) return;
    // Zähler "Neuer Code in 0:42" jede Sekunde neu zeichnen
    if (flow.resendIn > 0 && _tick == null) {
      _tick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() {});
        if (flow.resendIn == 0) {
          _tick?.cancel();
          _tick = null;
        }
      });
    }
    final waiting = flow.step == AuthStep.verifySignup && flow.canAutoConfirm && !api.isSignedIn;
    if (waiting && _confirmPoll == null) {
      _polls = 0;
      _confirmPoll = Timer.periodic(const Duration(seconds: 15), (_) {
        if (++_polls > 40) {
          _confirmPoll?.cancel();
          return;
        }
        _checkConfirmed();
      });
    } else if (!waiting && _confirmPoll != null) {
      _confirmPoll?.cancel();
      _confirmPoll = null;
    }
    setState(() {});
  }

  /// Zurück aus der Mail (Tab gewechselt): gleich nachsehen.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkConfirmed();
  }

  Future<void> _checkConfirmed({bool manual = false}) async {
    if (flow.step != AuthStep.verifySignup) return;
    if (await flow.checkConfirmed(manual: manual) && mounted) {
      _doneMessage = 'E-Mail bestätigt. ${_welcome()}';
      TextInput.finishAutofillContext();
      unawaited(SupabaseService.touchLastSeen());
      setState(() {});
    }
  }

  /// Was nach dem Registrieren passiert ist, je nach Einladung.
  String _welcome() {
    final i = flow.inviteInfo;
    if (i == null) return 'Du bist angemeldet.';
    return i.isApp ? 'Deine eigene Liste ist angelegt.' : 'Du bist jetzt in „${i.household}“.';
  }

  void _go(AuthStep step) {
    _code.clear();
    _password.clear();
    flow.goTo(step, email: _email.text.trim().isEmpty ? null : _email.text);
  }

  Future<void> _perform(AuthAction a) async {
    if (a == AuthAction.forgotPassword || a == AuthAction.goSignIn) {
      _password.clear();
      _code.clear();
    }
    await flow.perform(a);
  }

  Future<void> _submit() async {
    var ok = false;
    switch (flow.step) {
      case AuthStep.signIn:
        ok = await flow.signIn(_email.text, _password.text);
        if (ok && api.isSignedIn) unawaited(SupabaseService.touchLastSeen());
      case AuthStep.signUp:
        _inviteDebounce?.cancel();
        ok = await flow.signUp(_email.text, _password.text, _invite.text, username: _username.text);
        _showCodeEntry = false;
        if (ok && api.isSignedIn) {
          // Server hat gleich angemeldet (E-Mail-Bestätigung aus)
          _doneMessage = 'Konto angelegt. ${_welcome()}';
          unawaited(SupabaseService.touchLastSeen());
        }
      case AuthStep.verifySignup:
        if (!_showCodeEntry) return _checkConfirmed(manual: true);
        ok = await flow.verifySignup(_code.text);
        if (ok) _doneMessage = 'E-Mail bestätigt. ${_welcome()}';
      case AuthStep.forgot:
        ok = await flow.requestReset(_email.text);
        if (ok) _code.clear();
      case AuthStep.resetCode:
        ok = await flow.resetWithCode(_code.text, _password.text);
        if (ok) _doneMessage = 'Neues Passwort gespeichert. Du bist angemeldet.';
      case AuthStep.linkFailed:
        _go(AuthStep.forgot);
        return;
    }
    // Schlüsselbund: E-Mail und Passwort erst nach Erfolg speichern
    if (ok && (flow.step == AuthStep.signUp || flow.step == AuthStep.verifySignup || api.isSignedIn)) {
      TextInput.finishAutofillContext();
    }
    if (ok && flow.step == AuthStep.verifySignup) _code.clear();
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = api.isSignedIn;
    return Scaffold(
      appBar: AppBar(
        title: Text(signedIn ? 'Konto' : _title),
        leading: !signedIn && flow.canGoBack
            ? IconButton(
                key: const Key('account_back'),
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Zurück',
                onPressed: flow.busy ? null : flow.back,
              )
            : null,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpace.l),
          children: signedIn
              ? _signedIn()
              : [AutofillGroup(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _form()))],
        ),
      ),
    );
  }

  String get _title => switch (flow.step) {
        AuthStep.signIn => 'Anmelden',
        AuthStep.signUp => 'Registrieren',
        AuthStep.verifySignup => 'E-Mail bestätigen',
        AuthStep.forgot || AuthStep.resetCode => 'Passwort zurücksetzen',
        AuthStep.linkFailed => 'Link ungültig',
      };

  List<Widget> _signedIn() => [
        if (_doneMessage != null) ...[
          _Note.ok(_doneMessage!),
          const SizedBox(height: AppSpace.l),
        ],
        const Text('Angemeldet als', style: AppText.small),
        const SizedBox(height: AppSpace.xs),
        Text(api.email ?? '', style: AppText.bodyStrong),
        const SizedBox(height: AppSpace.xl),
        if (Navigator.canPop(context)) ...[
          FilledButton(
            key: const Key('account_done'),
            onPressed: () => Navigator.pop(context),
            child: const Text('Fertig'),
          ),
          const SizedBox(height: AppSpace.s),
        ],
        OutlinedButton(
          key: const Key('account_change_password'),
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => NewPasswordScreen(api: api))),
          child: const Text('Passwort ändern'),
        ),
        const SizedBox(height: AppSpace.s),
        OutlinedButton(
          onPressed: () async {
            await api.signOut();
            _doneMessage = null;
            _go(AuthStep.signIn);
          },
          child: const Text('Abmelden'),
        ),
      ];

  List<Widget> _form() {
    final s = flow.step;
    final emailEditable = s == AuthStep.signIn || s == AuthStep.signUp || s == AuthStep.forgot;
    // Bestätigen: zuerst der Link aus der Mail, der Code nur auf Wunsch
    final codeMode = _showCodeEntry || !flow.canAutoConfirm;
    final needsCode = (s == AuthStep.verifySignup && codeMode) || s == AuthStep.resetCode;
    final needsPassword = s == AuthStep.signIn || s == AuthStep.signUp || s == AuthStep.resetCode;
    return [
      // Logo (Schild aus dem Wappen) über Anmelden und Registrieren
      if (s == AuthStep.signIn || s == AuthStep.signUp) ...[
        Center(child: Image.asset('assets/branding/schild_512.png', height: 72, semanticLabel: 'Logo')),
        const SizedBox(height: AppSpace.l),
      ],
      if (_intro(s) case final intro?) ...[
        Text(intro, style: AppText.small),
        const SizedBox(height: AppSpace.l),
      ],
      if (flow.info != null) ...[
        _Note.info(flow.info!),
        const SizedBox(height: AppSpace.l),
      ],
      // Einladung zuerst: Sie entscheidet, ob Registrieren überhaupt geht
      if (s == AuthStep.signUp) ...[
        ..._inviteSection(),
        const SizedBox(height: AppSpace.m),
        TextField(
          key: const Key('account_username'),
          controller: _username,
          autofillHints: const [AutofillHints.nickname],
          textCapitalization: TextCapitalization.words,
          maxLength: 30,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Benutzername',
            helperText: 'So sehen dich die anderen in Gruppen',
            counterText: '',
          ),
        ),
        const SizedBox(height: AppSpace.m),
      ],
      if (s == AuthStep.verifySignup && !codeMode) ...[
        const Row(children: [
          Icon(Icons.mark_email_unread_outlined, color: AppColors.primaryDark),
          SizedBox(width: AppSpace.s),
          Expanded(child: Text('Warte auf die Bestätigung …', key: Key('account_waiting'), style: AppText.bodyStrong)),
        ]),
        const SizedBox(height: AppSpace.s),
        const Text(
          'Der Link öffnet eine Seite mit „Erfolgreich“. Die kannst du schließen und hierher zurückkehren.',
          style: AppText.small,
        ),
        const SizedBox(height: AppSpace.l),
      ],
      if (emailEditable)
        TextField(
          key: const Key('account_email'),
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.username, AutofillHints.email],
          autocorrect: false,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(labelText: 'E-Mail'),
          onSubmitted: s == AuthStep.forgot ? (_) => _submit() : null,
        )
      else if (s != AuthStep.linkFailed)
        Row(children: [
          Expanded(child: Text(flow.email, style: AppText.bodyStrong)),
          TextButton(
            key: const Key('account_change_email'),
            onPressed: flow.busy ? null : () => _go(s == AuthStep.verifySignup ? AuthStep.signUp : AuthStep.forgot),
            child: const Text('E-Mail ändern'),
          ),
        ]),
      if (needsCode) ...[
        const SizedBox(height: AppSpace.m),
        TextField(
          key: const Key('account_code'),
          controller: _code,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          autofillHints: const [AutofillHints.oneTimeCode],
          maxLength: 10,
          textInputAction: s == AuthStep.resetCode ? TextInputAction.next : TextInputAction.done,
          decoration: const InputDecoration(labelText: 'Code aus der Mail', counterText: ''),
          onSubmitted: s == AuthStep.verifySignup ? (_) => _submit() : null,
        ),
      ],
      if (needsPassword) ...[
        const SizedBox(height: AppSpace.m),
        TextField(
          key: const Key('account_password'),
          controller: _password,
          obscureText: !_showPassword,
          autocorrect: false,
          enableSuggestions: false,
          autofillHints: [s == AuthStep.signIn ? AutofillHints.password : AutofillHints.newPassword],
          decoration: InputDecoration(
            labelText: s == AuthStep.signIn ? 'Passwort' : 'Neues Passwort',
            helperText: s == AuthStep.signIn ? null : 'Mindestens 8 Zeichen',
            suffixIcon: IconButton(
              key: const Key('account_show_password'),
              tooltip: _showPassword ? 'Passwort verbergen' : 'Passwort zeigen',
              icon: Icon(_showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
              onPressed: () => setState(() => _showPassword = !_showPassword),
            ),
          ),
          onSubmitted: (_) => _submit(),
        ),
      ],
      if (flow.error != null) ...[
        const SizedBox(height: AppSpace.l),
        _Note.error(flow.error!),
        for (final a in flow.actions)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s),
            child: OutlinedButton(
              key: Key('account_action_${a.name}'),
              onPressed: flow.busy || (a == AuthAction.resendCode && !flow.canResend) ? null : () => _perform(a),
              child: Text(_actionLabel(a)),
            ),
          ),
      ],
      const SizedBox(height: AppSpace.xl),
      FilledButton(
        key: const Key('account_submit'),
        onPressed: flow.busy ? null : _submit,
        child: flow.busy
            ? const SizedBox(
                width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : Text(switch (s) {
                AuthStep.signIn => 'Anmelden',
                AuthStep.signUp => 'Konto anlegen',
                AuthStep.verifySignup => codeMode ? 'Bestätigen' : 'Ich habe den Link angetippt',
                AuthStep.forgot => 'Code schicken',
                AuthStep.resetCode => 'Passwort speichern',
                AuthStep.linkFailed => 'Neuen Code anfordern',
              }),
      ),
      const SizedBox(height: AppSpace.m),
      ..._links(s),
    ];
  }

  /// Einladungscode mit Prüfung beim Tippen. Kam er per Link und gilt, steht
  /// statt des Felds nur noch "Du bist eingeladen" da.
  List<Widget> _inviteSection() {
    final state = flow.invite;
    final info = flow.inviteInfo;
    if (_inviteFromLink && state == InviteState.valid && info != null) {
      return [
        _Note.ok(
          '${info.headline} Jetzt nur noch Name, E-Mail und Passwort.',
          key: const Key('account_invite_ok'),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            key: const Key('account_invite_change'),
            onPressed: () => setState(() => _inviteFromLink = false),
            child: const Text('Anderen Code eingeben'),
          ),
        ),
      ];
    }
    final (IconData? icon, Color color, String? text) = switch (state) {
      InviteState.checking => (null, AppColors.inkMuted, 'Code wird geprüft …'),
      InviteState.valid => (
          Icons.check_circle,
          AppColors.primaryDark,
          info == null
              ? 'Einladung gültig'
              : info.isApp
                  ? 'Einladung in die App${info.from == null ? '' : ' von ${info.from}'}, mit eigener Liste'
                  : 'Einladung in „${info.household}“${info.owner ? ' (mit gleichen Rechten)' : ''}'
                      '${info.from == null ? '' : ' von ${info.from}'}'
        ),
      InviteState.invalid => (Icons.error_outline, AppColors.danger, 'Code gilt nicht: vertippt, abgelaufen oder benutzt'),
      InviteState.unknown => (Icons.wifi_off, AppColors.inkMuted, 'Gerade nicht prüfbar, wird beim Anlegen geprüft'),
      InviteState.empty => (null, AppColors.inkMuted, null),
    };
    return [
      TextField(
        key: const Key('account_invite'),
        controller: _invite,
        textCapitalization: TextCapitalization.characters,
        autocorrect: false,
        enableSuggestions: false,
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(
          labelText: 'Einladungscode',
          hintText: 'XXXX-XXXX-XXXX-XXXX',
          suffixIcon: icon == null ? null : Icon(icon, color: color),
        ),
        onChanged: (v) {
          _inviteDebounce?.cancel();
          _inviteDebounce = Timer(const Duration(milliseconds: 350), () => flow.checkInvite(v));
        },
      ),
      if (text != null)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs, left: AppSpace.xs),
          child: Row(children: [
            if (state == InviteState.checking) ...[
              const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.5)),
              const SizedBox(width: AppSpace.s),
            ],
            Expanded(
              child: Text(text, key: const Key('account_invite_status'), style: AppText.small.copyWith(color: color)),
            ),
          ]),
        ),
    ];
  }

  String? _intro(AuthStep s) => switch (s) {
        AuthStep.signUp when _inviteFromLink => null,
        AuthStep.signUp => 'Registrieren geht mit einer Einladung von jemandem, der die App schon nutzt. '
            'Mit dem Einladungslink steht der Code schon drin.',
        AuthStep.forgot => 'Wir schicken dir einen Code per Mail. Damit setzt du hier in der App ein neues Passwort.',
        AuthStep.linkFailed => 'Kein Problem: Fordere einfach einen Code an und gib ihn hier in der App ein.',
        _ => null,
      };

  String _actionLabel(AuthAction a) => switch (a) {
        AuthAction.forgotPassword => 'Passwort vergessen?',
        AuthAction.goSignIn => 'Zur Anmeldung',
        AuthAction.resendCode => _resendLabel,
        AuthAction.retry => 'Erneut versuchen',
        AuthAction.haveCode => 'Ich habe schon einen Code',
      };

  String get _resendLabel {
    final s = flow.resendIn;
    final what = flow.step == AuthStep.verifySignup ? 'Neue Mail schicken' : 'Neuen Code schicken';
    if (s == 0) return what;
    return '$what (in ${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')})';
  }

  List<Widget> _links(AuthStep s) {
    Widget link(String label, VoidCallback? onTap, {Key? key}) =>
        TextButton(key: key, onPressed: flow.busy ? null : onTap, child: Text(label));
    final resendShown = flow.actions.contains(AuthAction.resendCode);
    return switch (s) {
      AuthStep.signIn => [
          link('Neu hier? Registrieren', () => _go(AuthStep.signUp)),
          link('Passwort vergessen', () => _go(AuthStep.forgot), key: const Key('account_forgot')),
        ],
      AuthStep.signUp => [link('Schon ein Konto? Anmelden', () => _go(AuthStep.signIn))],
      AuthStep.verifySignup => [
          if (!resendShown)
            link(_resendLabel, flow.canResend ? flow.resend : null, key: const Key('account_resend')),
          if (flow.canAutoConfirm)
            link(_showCodeEntry ? 'Doch lieber den Link nehmen' : 'Stattdessen Code aus der Mail eingeben',
                () => setState(() => _showCodeEntry = !_showCodeEntry),
                key: const Key('account_code_toggle')),
          const Text(
            'Keine Mail? Schau im Spam-Ordner nach. Link und Code gelten eine Stunde, immer nur die neueste Mail.',
            style: AppText.small,
            textAlign: TextAlign.center,
          ),
          link('Zur Anmeldung', () => _go(AuthStep.signIn)),
        ],
      AuthStep.resetCode => [
          if (!resendShown)
            link(_resendLabel, flow.canResend ? flow.resend : null, key: const Key('account_resend')),
          const Text(
            'Keine Mail? Schau im Spam-Ordner nach. Der Code gilt eine Stunde, immer nur der neueste.',
            style: AppText.small,
            textAlign: TextAlign.center,
          ),
        ],
      AuthStep.forgot => [
          link('Ich habe schon einen Code', () => flow.perform(AuthAction.haveCode),
              key: const Key('account_have_code')),
          link('Zurück zur Anmeldung', () => _go(AuthStep.signIn)),
        ],
      AuthStep.linkFailed => [link('Zur Anmeldung', () => _go(AuthStep.signIn))],
    };
  }
}

/// Neues Passwort, wenn man schon angemeldet ist: über "Passwort ändern" oder
/// nach dem Link aus der Mail. Verlangt der Server zur Sicherheit einen Code,
/// schickt der Bildschirm ihn selbst und fragt ihn hier ab.
class NewPasswordScreen extends StatefulWidget {
  final AccountApi api;
  const NewPasswordScreen({super.key, this.api = const AccountApi()});

  @override
  State<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends State<NewPasswordScreen> {
  @override
  void initState() {
    super.initState();
    Telemetry.screen('konto_passwort_aendern');
  }

  final _password = TextEditingController();
  final _code = TextEditingController();
  late final _email = TextEditingController(text: widget.api.email ?? '');
  bool _busy = false;
  bool _done = false;
  bool _needsCode = false;
  bool _show = false;
  String? _error;
  String? _info;

  @override
  void dispose() {
    for (final c in [_password, _code, _email]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final problem = AuthFlow.checkPassword(_password.text) ?? (_needsCode ? AuthFlow.checkCode(_code.text) : null);
    if (problem != null) return setState(() => _error = problem);
    await _guard(() async {
      if (_needsCode) {
        await widget.api.resetPassword(_email.text, _code.text.trim(), _password.text);
      } else {
        await widget.api.updatePassword(_password.text);
      }
      TextInput.finishAutofillContext(); // Schlüsselbund: unter der E-Mail speichern
      _done = true;
    }, onError: (e) async {
      // Server will einen Nachweis: Code per Mail schicken und hier abfragen
      if (!_needsCode && e.kind == AuthErrorKind.reauthNeeded && _email.text.isNotEmpty) {
        await widget.api.requestPasswordReset(_email.text);
        _needsCode = true;
        _error = null;
        _info = 'Zur Sicherheit brauchen wir einen Code. Er ist an ${_email.text} unterwegs.';
      }
    });
  }

  Future<void> _guard(Future<void> Function() action, {Future<void> Function(AccountException e)? onError}) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on AccountException catch (e) {
      _error = e.message;
      try {
        await onError?.call(e);
      } on AccountException catch (e2) {
        _error = e2.message;
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Neues Passwort')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpace.l),
          children: _done
              ? [
                  const _Note.ok('Gespeichert. Du kannst dich jetzt überall mit dem neuen Passwort anmelden, '
                      'auch in der App auf dem Home-Bildschirm.'),
                  const SizedBox(height: AppSpace.xl),
                  FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Fertig')),
                ]
              : [
                  if (_info != null) ...[
                    _Note.info(_info!),
                    const SizedBox(height: AppSpace.l),
                  ],
                  AutofillGroup(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (_email.text.isNotEmpty) ...[
                        TextField(
                          controller: _email,
                          readOnly: true,
                          autofillHints: const [AutofillHints.username, AutofillHints.email],
                          decoration: const InputDecoration(labelText: 'E-Mail'),
                        ),
                        const SizedBox(height: AppSpace.m),
                      ],
                      if (_needsCode) ...[
                        TextField(
                          key: const Key('new_password_code'),
                          controller: _code,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          autofillHints: const [AutofillHints.oneTimeCode],
                          maxLength: 10,
                          decoration: const InputDecoration(labelText: 'Code aus der Mail', counterText: ''),
                        ),
                        const SizedBox(height: AppSpace.m),
                      ],
                      TextField(
                        key: const Key('new_password'),
                        controller: _password,
                        obscureText: !_show,
                        autofillHints: const [AutofillHints.newPassword],
                        decoration: InputDecoration(
                          labelText: 'Neues Passwort',
                          helperText: 'Mindestens 8 Zeichen',
                          suffixIcon: IconButton(
                            tooltip: _show ? 'Passwort verbergen' : 'Passwort zeigen',
                            icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                            onPressed: () => setState(() => _show = !_show),
                          ),
                        ),
                        onSubmitted: (_) => _save(),
                      ),
                    ]),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: AppSpace.l),
                    _Note.error(_error!),
                  ],
                  const SizedBox(height: AppSpace.xl),
                  FilledButton(
                    key: const Key('new_password_save'),
                    onPressed: _busy ? null : _save,
                    child: const Text('Passwort speichern'),
                  ),
                  const SizedBox(height: AppSpace.m),
                  TextButton(
                    onPressed: _busy ? null : () => Navigator.pop(context),
                    child: const Text('Abbrechen'),
                  ),
                ],
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  final String text;
  final Color color;
  final Color ink;
  const _Note.info(this.text)
      : color = AppColors.infoSoft,
        ink = AppColors.info;
  const _Note.error(this.text)
      : color = AppColors.dangerSoft,
        ink = AppColors.danger;
  const _Note.ok(this.text, {super.key})
      : color = AppColors.primaryFaint,
        ink = AppColors.primaryDark;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(AppSpace.m),
        decoration: BoxDecoration(color: color, borderRadius: AppRadius.medium),
        child: Text(text, style: AppText.small.copyWith(color: ink)),
      );
}
