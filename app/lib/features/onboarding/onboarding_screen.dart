// app/lib/features/onboarding/onboarding_screen.dart
//
// Startbildschirm beim ersten Öffnen: Wappen in der Mitte, darunter der Weg
// hinein: Konto anlegen, Anmelden oder erst ohne Konto ansehen.
// Jeder Knopf zählt fürs Entwickler-Dashboard (Registrierungs-Trichter).

import 'package:flutter/material.dart';
import '../../core/services/analytics_service.dart';
import '../../core/services/preferences_storage.dart';
import '../../core/services/supabase_service.dart';
import '../../core/services/telemetry.dart';
import '../../core/theme/app_theme.dart';
import '../../main.dart';
import '../account/account_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  @override
  void initState() {
    super.initState();
    Telemetry.screen('start');
  }

  Future<void> _finish({required String via}) async {
    AnalyticsService.trackOnboardingStep(0, skipped: false);
    Telemetry.track('start_done', props: {'via': via, 'signed_in': SupabaseService.isSignedIn});
    await PreferencesStorage.setOnboardingCompleted(true);
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const MainNavigationShell(),
        transitionsBuilder: (_, animation, __, child) => FadeTransition(opacity: animation, child: child),
        transitionDuration: const Duration(milliseconds: 250),
      ),
    );
  }

  /// Konto anlegen oder anmelden. Zurück ohne Konto: bleibt auf dem Start.
  Future<void> _account(AuthStep step) async {
    Telemetry.track(step == AuthStep.signUp ? 'start_register_tap' : 'start_signin_tap');
    await Navigator.push(context, MaterialPageRoute(builder: (_) => AccountScreen(start: step)));
    if (!mounted) return;
    if (SupabaseService.isSignedIn) {
      await _finish(via: step == AuthStep.signUp ? 'register' : 'signin');
    }
  }

  @override
  @override
  Widget build(BuildContext context) {
    // Wappen waagerecht mittig, senkrecht im oberen Drittel der freien Fläche,
    // Höhe 24 % des Bildschirms (140–210 px). Der Ladebildschirm in
    // web/index.html hat dieselbe Größe, steht dort aber genau in der Mitte.
    // Sehr kleine Bildschirme: alles scrollt statt überzulaufen.
    return Scaffold(
      backgroundColor: AppColors.background,
      body: LayoutBuilder(builder: (context, box) {
        final crestHeight = (box.maxHeight * 0.24).clamp(140.0, 210.0);
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: IntrinsicHeight(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(AppSpace.xl, 0, AppSpace.xl, MediaQuery.paddingOf(context).bottom),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Spacer(),
                        Center(
                          child: Image.asset(
                            'assets/branding/wappen.png',
                            key: const Key('start_crest'),
                            height: crestHeight,
                            semanticLabel: 'Wappen',
                            filterQuality: FilterQuality.medium,
                          ),
                        ),
                        Expanded(flex: 2, child: _below()),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _below() {
    final server = !SupabaseService.isDemoMode;
    void guest() {
      Telemetry.track('start_guest_tap');
      _finish(via: 'guest');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpace.xl),
        const Text(
          'Einkaufs-Optimierer',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 26, height: 1.15, fontWeight: FontWeight.w600, color: AppColors.ink),
        ),
        const SizedBox(height: AppSpace.s),
        const Text(
          'Gemeinsame Einkaufsliste, aufgeteilt auf die günstigsten Märkte in deiner Nähe.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 15, height: 1.4, color: AppColors.inkMuted),
        ),
        const Spacer(),
        const SizedBox(height: AppSpace.l),
        if (server) ...[
          FilledButton(
            key: const Key('start_register'),
            onPressed: () => _account(AuthStep.signUp),
            child: const Text('Konto anlegen'),
          ),
          const SizedBox(height: AppSpace.s),
          OutlinedButton(
            key: const Key('start_signin'),
            onPressed: () => _account(AuthStep.signIn),
            child: const Text('Ich habe schon ein Konto'),
          ),
          const SizedBox(height: AppSpace.xs),
          TextButton(key: const Key('start_guest'), onPressed: guest, child: const Text('Erst ohne Konto ansehen')),
        ] else
          FilledButton(key: const Key('start_guest'), onPressed: guest, child: const Text('Liste anlegen')),
        const SizedBox(height: AppSpace.m),
        const Text(
          'Konto anlegen geht mit einem Einladungscode aus einem Haushalt. '
          'Die App zählt anonym, welche Bildschirme genutzt werden (abschaltbar im Profil).',
          textAlign: TextAlign.center,
          style: AppText.tiny,
        ),
        const SizedBox(height: AppSpace.l),
      ],
    );
  }
}