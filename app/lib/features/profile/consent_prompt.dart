// app/lib/features/profile/consent_prompt.dart
//
// Einmalige Frage, ob die Nutzung mitgezählt werden darf. Beide Antworten sind
// gleich groß. Wegtippen geht nicht, damit „keine Antwort“ nie „ja“ heißt.

import 'package:flutter/material.dart';

import '../../core/services/supabase_service.dart';
import '../../core/services/telemetry.dart';
import '../../core/theme/app_theme.dart';

Future<void> askTelemetryConsent(BuildContext context, {bool force = false}) async {
  if (!Telemetry.needsDecision || (SupabaseService.isDemoMode && !force)) return;
  final yes = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) => PopScope(
      canPop: false,
      child: AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Dürfen wir mitzählen?', style: AppText.title),
        constraints: const BoxConstraints(maxWidth: 440),
        content: const Text(
          'Wir würden gern sehen, welche Bildschirme genutzt werden und wo es hakt. '
          'Dafür speichern wir eine zufällige Kennung auf deinem Gerät und, wenn du angemeldet bist, dein Konto dazu. '
          'Nie dabei: Artikel, Beträge, deine E-Mail.\n\n'
          'Die Daten liegen nur auf unserem Server und werden nach 180 Tagen gelöscht. '
          'Die App geht ohne genauso gut. Ändern kannst du das jederzeit im Profil.',
          style: AppText.body,
        ),
        actions: [
          Row(children: [
            Expanded(
              child: OutlinedButton(key: const Key('consent_no'), onPressed: () => Navigator.pop(context, false), child: const Text('Nein')),
            ),
            const SizedBox(width: AppSpace.s),
            Expanded(
              child: OutlinedButton(key: const Key('consent_yes'), onPressed: () => Navigator.pop(context, true), child: const Text('Ja')),
            ),
          ]),
        ],
      ),
    ),
  );
  if (yes != null) await Telemetry.setEnabled(yes);
}
