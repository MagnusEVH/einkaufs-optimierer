import 'package:einkaufs_optimierer/core/config/app_config.dart';
import 'package:einkaufs_optimierer/core/services/supabase_service.dart';
import 'package:einkaufs_optimierer/features/onboarding/onboarding_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => AppConfig.legalReady = false);

  testWidgets('Impressum und Datenschutz auf dem Start nur, wenn veröffentlicht', (tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 3;
    await SupabaseService.initialize(supabaseUrl: '', supabaseKey: '');
    // Auch auf dem kleinsten iPhone ohne Überlauf
    for (final size in const [Size(320, 568), Size(390, 844)]) {
      tester.view.physicalSize = size * 3;
      for (final ready in [false, true]) {
        AppConfig.legalReady = ready;
        await tester.pumpWidget(MaterialApp(home: OnboardingScreen(key: UniqueKey())));
        await tester.pump();
        expect(find.byKey(const Key('link_impressum')), ready ? findsOneWidget : findsNothing);
        expect(find.byKey(const Key('link_datenschutz')), ready ? findsOneWidget : findsNothing);
        expect(tester.takeException(), isNull);
      }
    }
  });
}
