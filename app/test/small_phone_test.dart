// Kleines Handy (320 Punkt), Schrift 100 % und 135 %: Hinweis „übernehmen?“,
// Angebote und Profil laufen nicht über und bleiben lesbar.

import 'dart:io';

import 'package:einkaufs_optimierer/core/services/catalog_service.dart';
import 'package:einkaufs_optimierer/core/services/household_service.dart';
import 'package:einkaufs_optimierer/core/services/preferences_storage.dart';
import 'package:einkaufs_optimierer/core/services/supabase_service.dart';
import 'package:einkaufs_optimierer/core/services/wallet_service.dart';
import 'package:einkaufs_optimierer/core/theme/app_theme.dart';
import 'package:einkaufs_optimierer/features/profile/profile_screen.dart';
import 'package:einkaufs_optimierer/features/shopping_list/list_strips.dart';
import 'package:einkaufs_optimierer/features/shopping_list/shopping_list_controller.dart';
import 'package:einkaufs_optimierer/features/wallet/wallet_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'household_test.dart' show FakeHouseholdApi;

class _Importable extends ShoppingListController {
  @override
  Future<void> loadInitialItems() async => state = const ShoppingListState(shared: true, importable: 6);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    // Echte Schriften der App, die Testschrift ist viel breiter
    ByteData font(String name) => ByteData.sublistView(File('assets/fonts/$name.ttf').readAsBytesSync());
    await (FontLoader('Roboto')
          ..addFont(Future.value(font('Roboto-Regular')))
          ..addFont(Future.value(font('Roboto-Medium'))))
        .load();
    await (FontLoader(AppText.strong)..addFont(Future.value(font('Roboto-Medium')))).load();
    await (FontLoader('Fredoka')..addFont(Future.value(font('Fredoka')))).load();
    await CatalogService.loadCatalog();
    await WalletService.loadScrapedOffers(forceRefresh: true);
    await SupabaseService.initialize(supabaseUrl: '', supabaseKey: '');
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PreferencesStorage.simulateReload();
  });

  for (final scale in const [1.0, 1.35]) {
    Future<void> show(WidgetTester tester, Widget child, {List<dynamic> overrides = const []}) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 6000); // alles auf einmal bauen
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [...overrides],
        child: MaterialApp(
          theme: buildAppTheme(),
          builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: w!),
          home: child,
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    testWidgets('Angebote und Profil bei $scale', (tester) async {
      await show(tester, const WalletScreen());
      await show(tester, const ProfileScreen());
    });

    testWidgets('„Artikel übernehmen?“ bei $scale', (tester) async {
      await show(tester, const Scaffold(body: Padding(padding: EdgeInsets.all(16), child: SyncStrip())), overrides: [
        shoppingListProvider.overrideWith((ref) => _Importable()),
        householdApiProvider.overrideWithValue(FakeHouseholdApi()),
      ]);
      final text = find.textContaining('von diesem Gerät');
      expect(text, findsOneWidget);
      expect(tester.getSize(text).height, lessThan(90), reason: 'nicht Buchstabe für Buchstabe umbrechen');
      expect(find.byKey(const Key('import_yes')), findsOneWidget);
      expect(tester.getSize(find.byKey(const Key('sync_bar'))).height, lessThan(240));
    });
  }
}
