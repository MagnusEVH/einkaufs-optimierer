// Einzahl und Mehrzahl, deutsche Anführungszeichen, keine internen Wörter.
// Die geänderten Texte müssen auch bei 320 Punkt Breite und 135 % Schrift passen.

import 'dart:convert';
import 'dart:io';

import 'package:einkaufs_optimierer/core/models/loyalty_wallet.dart';
import 'package:einkaufs_optimierer/core/models/store.dart';
import 'package:einkaufs_optimierer/core/services/catalog_service.dart';
import 'package:einkaufs_optimierer/core/services/expense_service.dart';
import 'package:einkaufs_optimierer/core/services/household_service.dart';
import 'package:einkaufs_optimierer/core/services/offer_import_service.dart';
import 'package:einkaufs_optimierer/core/services/preferences_storage.dart';
import 'package:einkaufs_optimierer/core/services/supabase_service.dart';
import 'package:einkaufs_optimierer/core/services/wallet_service.dart';
import 'package:einkaufs_optimierer/core/theme/app_theme.dart';
import 'package:einkaufs_optimierer/features/household/household_screen.dart';
import 'package:einkaufs_optimierer/features/profile/profile_screen.dart';
import 'package:einkaufs_optimierer/features/shopping_list/shopping_list_controller.dart';
import 'package:einkaufs_optimierer/features/shopping_list/shopping_list_screen.dart';
import 'package:einkaufs_optimierer/features/stores_map/widgets/selected_store_sheet.dart';
import 'package:einkaufs_optimierer/features/stores_map/widgets/store_list_view.dart';
import 'package:einkaufs_optimierer/features/wallet/import_offers_screen.dart';
import 'package:einkaufs_optimierer/features/wallet/wallet_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'expense_service_test.dart' show FakeRemote;
import 'household_test.dart' show FakeHouseholdApi;
import 'list_sync_test.dart' show Device, FakeServer;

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
    await WalletService.loadScrapedOffers(forceRefresh: true); // vorab in echter Zeit
    await SupabaseService.initialize(supabaseUrl: '', supabaseKey: '');
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PreferencesStorage.simulateReload();
  });

  /// Zeigt [child] bei 320 Punkt Breite, mit normaler und mit 135 % Schrift.
  /// Ein Überlauf lässt den Test scheitern. [fits]: Der Bildschirm läuft an
  /// anderer Stelle schon über, dann müssen nur diese Texte in die Breite passen.
  Future<void> onSmallPhone(
    WidgetTester tester,
    Widget Function() child,
    Future<void> Function() check, {
    ProviderContainer Function()? container,
    List<Finder>? fits,
  }) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(320, 568) * 2;
    addTearDown(tester.view.reset);
    for (final scale in const [1.0, 1.35]) {
      final c = container?.call() ?? ProviderContainer();
      await tester.pumpWidget(UncontrolledProviderScope(
        key: UniqueKey(),
        container: c,
        child: MaterialApp(
          theme: buildAppTheme(),
          builder: (context, w) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: w!,
          ),
          home: child(),
        ),
      ));
      await tester.pumpAndSettle();
      await check();
      final error = tester.takeException();
      if (fits == null) {
        expect(error, isNull, reason: 'Schrift $scale');
      } else {
        for (final f in fits) {
          expect(f, findsOneWidget);
          final r = tester.getRect(f);
          expect(r.left >= 0 && r.right <= 320, isTrue, reason: 'Schrift $scale: $f $r');
        }
      }
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    }
  }

  Future<void> scrollTo(WidgetTester tester, Finder f) =>
      tester.scrollUntilVisible(f, 120, scrollable: find.byType(Scrollable).first);

  ImportBatch batch(String kind, int n) => OfferImportService.parsePayload(base64Url.encode(utf8.encode(json.encode({
        'v': 1, 'kind': kind, 'chain': 'rewe', 'source_url': 'https://www.rewe.de/x', 'captured_at': '2026-12-02T18:00:00Z',
        'valid_from': '2026-12-02', 'valid_to': '2026-12-02', 'valid_guessed': false,
        'offers': [
          for (final t in ['Kerrygold Irische Butter 250g', 'JA! H-MILCH 1,5%'].take(n)) {'title': t, 'price_cents': 99},
        ],
        if (kind == 'receipt')
          'receipt': {'v': 2, 'total_cents': 99 * n, 'lines': [
            for (var i = 0; i < n; i++) {'title': 'JA! H-MILCH 1,5%', 'line_cents': 99, 'quantity': 1, 'kind': 'artikel'},
          ]},
      }))))!;
  ProviderContainer expenses() => ProviderContainer(overrides: [expenseRemoteProvider.overrideWithValue(FakeRemote())]);

  test('counted: nur bei genau eins die Einzahl', () {
    expect([0, 1, 2, 11].map((n) => counted(n, 'Angebot', 'Angebote')), ['0 Angebote', '1 Angebot', '2 Angebote', '11 Angebote']);
  });

  for (final (n, offers, prices, lines) in [
    (1, '1 Angebot übernehmen', '1 Bonpreis übernehmen', '1 Zeile.'),
    (2, '2 Angebote übernehmen', '2 Bonpreise übernehmen', '2 Zeilen.'),
  ]) {
    testWidgets('Vorschau mit $n: Einzahl und Mehrzahl, kein „Katalog“', (tester) async {
      ImportBatch all(String kind) {
        final b = batch(kind, n);
        for (final c in b.candidates) {
          c.selected = true;
        }
        return b;
      }

      await onSmallPhone(tester, () => ImportOffersScreen(batch: all('offers')), () async {
        expect(find.text(offers), findsOneWidget);
        expect(find.textContaining('einem Produkt zugeordnet'), findsOneWidget);
        expect(find.textContaining('Katalog'), findsNothing);
      }, container: expenses);
      await onSmallPhone(tester, () => ImportOffersScreen(batch: all('receipt')), () async {
        expect(find.text(prices), findsOneWidget);
        await scrollTo(tester, find.textContaining(lines));
        expect(find.textContaining(lines), findsOneWidget);
      }, container: expenses);
    });
  }

  testWidgets('Vorschau: ohne Zuordnung steht da, was zu tun ist', (tester) async {
    await onSmallPhone(tester, () {
      final b = batch('offers', 1);
      b.candidates.single.product = null;
      return ImportOffersScreen(batch: b);
    }, () async {
      expect(find.text('→ Kein passendes Produkt, tippen zum Zuordnen'), findsOneWidget);
    }, container: expenses);
  });

  testWidgets('Angebote: Einzahl, Tiefstpreis erklärt, kein Dateiname', (tester) async {
    final active = WalletService.coupons.where((c) => c.isActive).toList();
    for (final c in active.skip(1)) {
      WalletService.toggleCoupon(c.id);
    }
    WalletService.setImportedOffers([
      WeeklyOffer(
        id: 'imp-fake',
        chain: SupermarketChain.rewe,
        productName: 'Butter',
        title: 'Butter',
        discountPriceCents: 199,
        regularPriceCents: 265,
        discountPercent: 25,
        lowest30Cents: 199, // gleich, nicht günstiger
        validTo: DateTime.now().add(const Duration(days: 1, hours: 2)),
      ),
    ]);
    addTearDown(() {
      WalletService.setImportedOffers(const []);
      for (final c in active.skip(1)) {
        WalletService.toggleCoupon(c.id);
      }
    });
    final low = find.byKey(const Key('offer_low30_imp-fake'));
    await onSmallPhone(tester, () => const WalletScreen(), () async {
      expect(find.text('1 Coupon'), findsOneWidget);
      await scrollTo(tester, find.textContaining('Deine Karten“'));
      await scrollTo(tester, find.text('Beispiele und Angebote, die du übernommen hast. Abgelaufene zählen nicht.'));
      expect(find.textContaining('uebernehmen.html'), findsNothing);
      await scrollTo(tester, low);
      expect(tester.widget<Text>(low).data, 'Tiefstpreis in 30 Tagen: 1,99 €');
      expect(tester.getSize(low).height, lessThan(30), reason: 'eine Zeile, nicht Wort für Wort untereinander');
      expect(find.text('war schon\nso günstig'), findsOneWidget);
      expect(find.text('Noch 1 Tag'), findsOneWidget);
    }, fits: [low, find.text('war schon\nso günstig'), find.text('Noch 1 Tag')]);
  });

  testWidgets('Profil: Fahrtkosten mit Komma und ohne Fachwort, „1 Stopp“', (tester) async {
    await onSmallPhone(tester, () => const ProfileScreen(), () async {
      await scrollTo(tester, find.text('Maximale Stopps je Einkauf'));
      expect(find.text('Fahrtkosten je Kilometer'), findsOneWidget);
      expect(find.text('0,30 € pro km'), findsOneWidget);
      await tester.ensureVisible(find.byType(DropdownButton<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButton<int>));
      await tester.pumpAndSettle();
      expect(find.text('1 Stopps'), findsNothing);
      await tester.tap(find.text('1 Stopp').last);
      await tester.pumpAndSettle();
      expect(find.text('Nur eine Filiale'), findsOneWidget);
      // Zweiter Durchgang wieder mit Werkseinstellung
      SharedPreferences.setMockInitialValues({});
      PreferencesStorage.simulateReload();
    }, fits: [find.text('Fahrtkosten je Kilometer'), find.text('0,30 € pro km'), find.text('Nur eine Filiale')]);
  });

  const store = Store(
    id: 's1', chain: SupermarketChain.rewe, name: 'REWE Musterstadt', address: 'Musterweg 1',
    latitude: 50, longitude: 8, clusterNum: 114,
  );

  testWidgets('Karte: keine interne Nummer, Knopf heißt überall gleich', (tester) async {
    await onSmallPhone(
      tester,
      () => Scaffold(body: StoreListView(stores: const [store], selectedStoreId: null, onPlanFromStore: (_) {})),
      () async {
        expect(find.textContaining('Cluster'), findsNothing);
        expect(find.byTooltip('Einkauf hier beginnen'), findsOneWidget);
      },
    );
    await onSmallPhone(
      tester,
      () => Scaffold(body: SelectedStoreSheet(store: store, onClose: () {}, onPlanFromStore: (_) {})),
      () async {
        expect(find.textContaining('Cluster'), findsNothing);
        expect(find.text('Einkauf hier beginnen'), findsOneWidget);
      },
      fits: [find.text('Einkauf hier beginnen')],
    );
  });

  testWidgets('Liste leeren: sagt, dass es alle in der Gruppe trifft', (tester) async {
    await onSmallPhone(tester, () => const Scaffold(body: ShoppingListScreen()), () async {
      await tester.enterText(find.byType(TextField).first, 'Milch');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Liste leeren'));
      await tester.pumpAndSettle();
      expect(find.textContaining('auch bei allen, mit denen du „Eltern“ teilst'), findsOneWidget);
    }, container: () => ProviderContainer(overrides: [
          householdApiProvider.overrideWithValue(FakeHouseholdApi()),
          listRemoteProvider.overrideWithValue(Device(FakeServer())),
        ]), fits: [find.textContaining('auch bei allen, mit denen')]);
  });

  testWidgets('Einladung: deutsche Anführungszeichen, auch im geteilten Text', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await onSmallPhone(tester, () => const HouseholdScreen(householdId: 'h1'), () async {
      await scrollTo(tester, find.byKey(const Key('invite_member')));
      expect(find.textContaining('unter „Einladungscode eingeben“ ein'), findsOneWidget);
    }, container: () => ProviderContainer(overrides: [householdApiProvider.overrideWithValue(FakeHouseholdApi())]));
    await onSmallPhone(
      tester,
      () => Scaffold(body: Builder(builder: (c) => TextButton(
          onPressed: () => showInviteCode(c, code: 'ABCD', household: 'WG'), child: const Text('auf')))),
      () async {
        await tester.tap(find.text('auf'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Kopieren'));
        await tester.pumpAndSettle();
        expect(copied, contains('Gruppe „WG“ bei Korbster'));
      },
    );
  });
}
