// „Deine Karten“ im Angebote-Tab: Leiste zeigt jedes Programm, Antippen öffnet
// die volle Karte, „Alle ›“ führt zur Unterseite Meine Apps.

import 'package:einkaufs_optimierer/core/services/loyalty_service.dart';
import 'package:einkaufs_optimierer/core/services/preferences_storage.dart';
import 'package:einkaufs_optimierer/features/my_apps/my_apps_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PreferencesStorage.simulateReload();
    LoyaltyService.reset();
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: Padding(padding: EdgeInsets.all(16), child: LoyaltyStrip())),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('Leiste zeigt Programme, Antippen öffnet die volle Karte', (tester) async {
    await pump(tester);
    expect(find.text('Deine Karten'), findsOneWidget);
    expect(find.byKey(const Key('loyalty-strip')), findsOneWidget);

    final first = LoyaltyService.programs.first;
    await tester.tap(find.byKey(Key('loyalty-${first.id}')));
    await tester.pumpAndSettle();
    expect(find.byType(ProgramCard), findsOneWidget);
    expect(find.descendant(of: find.byType(ProgramCard), matching: find.text('App öffnen')), findsOneWidget);
  });

  testWidgets('Alle › öffnet Meine Apps als Unterseite', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('loyalty-all')));
    await tester.pumpAndSettle();
    expect(find.byType(MyAppsScreen), findsOneWidget);
    expect(find.text('Meine Apps'), findsOneWidget);
  });

  testWidgets('Gescanntes Guthaben erscheint in der Mini-Karte', (tester) async {
    final p = LoyaltyService.programs.firstWhere((p) => p.balanceKind != null);
    await tester.runAsync(() => LoyaltyService.saveBalance(
          BalanceImport(programId: p.id, valueCents: 420, points: null),
          at: DateTime(2026, 12, 2),
        ));
    await pump(tester);
    expect(find.text('4,20 €'), findsOneWidget);
    expect(find.text('Stand 02.12.'), findsOneWidget);
  });
}
