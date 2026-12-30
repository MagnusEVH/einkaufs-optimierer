// app/lib/features/account/username_prompt.dart
//
// Benutzername für Konten, die noch keinen haben (vor dem 28.11. angelegt).
// Wird nach dem Start und nach dem Anmelden einmal gefragt, bis einer da ist.
// Namen dürfen sich doppeln; die E-Mail unterscheidet die Konten.

import 'dart:async';

import 'package:flutter/material.dart';
import '../../core/services/household_service.dart';
import '../../core/services/supabase_service.dart';
import '../../core/services/telemetry.dart';
import '../../core/theme/app_theme.dart';
import 'auth_flow.dart';

class UsernamePrompt {
  static bool _asking = false;

  /// Fragt nach dem Namen, falls angemeldet und noch keiner gesetzt ist.
  /// Netzfehler: still später noch einmal (beim nächsten Start).
  static Future<void> ensure(BuildContext context, {HouseholdApi api = const HouseholdApi()}) async {
    if (_asking || !SupabaseService.isSignedIn) return;
    _asking = true;
    try {
      final name = await api.myName();
      if (name.trim().isNotEmpty || !context.mounted) return;
      Telemetry.track('username_prompt_shown');
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _UsernameDialog(api: api),
      );
    } on AccountException {
      // offline o. ä.: nächstes Mal
    } finally {
      _asking = false;
    }
  }
}

class _UsernameDialog extends StatefulWidget {
  final HouseholdApi api;
  const _UsernameDialog({required this.api});

  @override
  State<_UsernameDialog> createState() => _UsernameDialogState();
}

class _UsernameDialogState extends State<_UsernameDialog> {
  final _name = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final problem = AuthFlow.checkUsername(_name.text);
    if (problem != null) return setState(() => _error = problem);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.setMyName(_name.text.trim());
      Telemetry.track('username_set', props: {'via': 'prompt'});
      if (mounted) Navigator.pop(context);
    } on AccountException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('Wie sollen dich die anderen sehen?'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text(
              'Neu: Jedes Konto hat einen Benutzernamen. Er steht in Gruppen und bei Einladungen. '
              'Ändern kannst du ihn später im Tab Liste: oben auf den Namen tippen, dann aufs Zahnrad, unter „Du“.',
              style: AppText.small,
            ),
            const SizedBox(height: AppSpace.m),
            TextField(
              key: const Key('username_prompt_field'),
              controller: _name,
              autofocus: true,
              maxLength: 30,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.nickname],
              decoration: InputDecoration(labelText: 'Benutzername', errorText: _error, counterText: ''),
              onSubmitted: (_) => _save(),
            ),
          ]),
          actions: [
            FilledButton(
              key: const Key('username_prompt_save'),
              onPressed: _busy ? null : _save,
              child: const Text('Speichern'),
            ),
          ],
        ),
      );
}

/// Ruft [UsernamePrompt.ensure] nach dem Start und bei jedem Anmelden.
class UsernameWatcher {
  StreamSubscription<Object?>? _sub;
  bool _wasSignedIn = false;

  void start(BuildContext Function() context) {
    _wasSignedIn = SupabaseService.isSignedIn;
    WidgetsBinding.instance.addPostFrameCallback((_) => UsernamePrompt.ensure(context()));
    _sub = SupabaseService.authChanges.listen((_) {
      final now = SupabaseService.isSignedIn;
      if (now && !_wasSignedIn) {
        // Kurz warten: Konto-Bildschirm zeigt erst "angemeldet"
        Future<void>.delayed(const Duration(milliseconds: 800), () => UsernamePrompt.ensure(context()));
      }
      _wasSignedIn = now;
    });
  }

  void dispose() => _sub?.cancel();
}
