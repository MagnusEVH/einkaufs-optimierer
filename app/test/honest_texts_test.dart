// Texte, die etwas versprechen (Daten, Löschen, Ersparnis): Sie müssen stimmen
// und auf dem kleinsten iPhone (320 Punkt) auch mit großer Schrift passen.

import 'dart:convert';
import 'dart:io';

import 'package:einkaufs_optimierer/core/services/catalog_service.dart';
import 'package:einkaufs_optimierer/core/services/community_price_service.dart';
import 'package:einkaufs_optimierer/core/services/expense_service.dart';
import 'package:einkaufs_optimierer/core/services/household_service.dart';
import 'package:einkaufs_optimierer/core/services/offer_import_service.dart';
import 'package:einkaufs_optimierer/core/services/preferences_storage.dart';
import 'package:einkaufs_optimierer/core/services/supabase_service.dart';
import 'package:einkaufs_optimierer/core/services/wallet_service.dart';
import 'package:einkaufs_optimierer/core/theme/app_theme.dart';
import 'package:einkaufs_optimierer/features/household/household_screen.dart';
import 'package:einkaufs_optimierer/features/onboarding/onboarding_screen.dart';
import 'package:einkaufs_optimierer/features/optimizer/trip_mode_panel.dart';
import 'package:einkaufs_optimierer/features/profile/price_sharing_tile.dart';
import 'package:einkaufs_optimierer/features/profile/profile_screen.dart';
import 'package:einkaufs_optimierer/features/trip/trip_controller.dart';
import 'package:einkaufs_optimierer/features/trip/trip_summary_screen.dart';
import 'package:einkaufs_optimierer/features/wallet/import_offers_screen.dart';
import 'package:einkaufs_optimierer/features/wallet/wallet_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'community_prices_test.dart' show FakeCommunityApi;
import 'expense_service_test.dart' show FakeRemote;
import 'household_test.dart' show FakeHouseholdApi;

class _AloneApi extends FakeHouseholdApi {
  @override
  Future<List<HouseholdMember>> members(String household) async => const [
        HouseholdMember(userId: 'me', name: 'Ich', role: HouseholdRole.owner, isMe: true),
      ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // Echte Schriften der App. Die Testschrift ist viel breiter und meldet
    // Überläufe, die es am Handy nicht gibt.
    ByteData font(String name) => ByteData.sublistView(File('assets/fonts/$name.ttf').readAsBytesSync());
    await (FontLoader('Roboto')
          ..addFont(Future.value(font('Roboto-Regular')))
          ..addFont(Future.value(font('Roboto-Medium'))))
        .load();
    await (FontLoader(AppText.strong)..addFont(Future.value(font('Roboto-Medium')))).load();
    await (FontLoader('Fredoka')..addFont(Future.value(font('Fredoka')))).load();
    await CatalogService.loadCatalog();
    await SupabaseService.initialize(supabaseUrl: '', supabaseKey: '');
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PreferencesStorage.simulateReload();
  });

  /// Zeigt [child] bei 320 Punkt Breite, einmal normal, einmal mit 135 % Schrift.
  /// [check] läuft in beiden Fällen; ein Überlauf lässt den Test scheitern.
  /// [only]: Der Bildschirm hat an anderer Stelle schon Überläufe (Überschriften,
  /// Auswahlfelder). Dann zählt nur, ob dieser Teil in die Breite passt.
  Future<void> onSmallPhone(
    WidgetTester tester,
    Widget Function() child,
    Future<void> Function() check, {
    ProviderContainer Function()? container,
    Finder? only,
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
      if (only == null) {
        expect(error, isNull, reason: 'Schrift $scale');
      } else {
        final texts = find.descendant(of: only, matching: find.byType(Text));
        expect(texts, findsWidgets);
        for (final e in texts.evaluate()) {
          final box = e.renderObject! as RenderBox;
          final left = box.localToGlobal(Offset.zero).dx;
          expect(left >= 0 && left + box.size.width <= 320, isTrue, reason: 'Schrift $scale: ${(e.widget as Text).data}');
        }
      }
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    }
  }

  Future<void> scrollTo(WidgetTester tester, Finder f) =>
      tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);

  ImportBatch batch(String kind) => OfferImportService.parsePayload(base64Url.encode(utf8.encode(json.encode({
        'v': 1, 'kind': kind, 'chain': 'rewe', 'source_url': 'https://www.rewe.de/x', 'captured_at': '2026-12-02T18:00:00Z',
        'valid_from': '2026-12-02', 'valid_to': '2026-12-02', 'valid_guessed': false,
        'offers': [{'title': 'JA! H-MILCH 1,5%', 'price_cents': 99}],
        if (kind == 'receipt')
          'receipt': {'v': 2, 'total_cents': 99, 'lines': [
            {'title': 'JA! H-MILCH 1,5%', 'line_cents': 99, 'quantity': 1, 'kind': 'artikel'},
          ]},
      }))))!;

  ProviderContainer expenses() =>
      ProviderContainer(overrides: [expenseRemoteProvider.overrideWithValue(FakeRemote())]);

  testWidgets('Bon: sagt, dass die Ausgabe mit Konto auf dem Server liegt', (tester) async {
    await onSmallPhone(tester, () => ImportOffersScreen(batch: batch('receipt')), () async {
      expect(find.textContaining('bleiben auf diesem Gerät'), findsNothing);
      expect(find.textContaining('Mit Konto kommt die gespeicherte Ausgabe auf unseren Server.'), findsOneWidget);
    }, container: expenses);
  });

  testWidgets('Angebote: bleiben wirklich auf dem Gerät, Satz unverändert', (tester) async {
    await onSmallPhone(tester, () => ImportOffersScreen(batch: batch('offers')), () async {
      expect(find.textContaining('Die Daten bleiben auf diesem Gerät.'), findsOneWidget);
    }, container: expenses);
  });

  testWidgets('Allein austreten: nennt Ausgaben und Ausgleiche, die mit gelöscht werden', (tester) async {
    await onSmallPhone(tester, () => const HouseholdScreen(householdId: 'h1'), () async {
      final leave = find.byKey(const Key('household_leave'));
      await scrollTo(tester, leave);
      expect(find.descendant(of: leave, matching: find.textContaining('Ausgaben und Ausgleichen')), findsOneWidget);
      await tester.ensureVisible(leave);
      await tester.pumpAndSettle();
      await tester.tap(leave);
      await tester.pumpAndSettle();
      expect(find.textContaining('mit Liste, allen Ausgaben und Ausgleichen gelöscht'), findsNWidgets(2), reason: 'Zeile und Rückfrage');
    }, container: () => ProviderContainer(overrides: [householdApiProvider.overrideWithValue(_AloneApi())]));
  });

  testWidgets('Keine Angebote: verweist auf die Wochenrunde, die darüber steht', (tester) async {
    WalletService.setImportedOffers(const []);
    await onSmallPhone(tester, () => const WalletScreen(), () async {
      await scrollTo(tester, find.text('Wochenrunde'));
      await scrollTo(tester, find.text('Zurzeit keine gültigen Angebote'));
      expect(find.textContaining('D1'), findsNothing);
      expect(find.text('Übernimm Angebote über die Wochenrunde weiter oben.'), findsOneWidget);
    }, only: find.widgetWithText(ListTile, 'Zurzeit keine gültigen Angebote'));
  });

  testWidgets('Profil: Standort und Nutzungsmessung nennen, wohin Daten gehen', (tester) async {
    await onSmallPhone(tester, () => const ProfileScreen(), () async {
      await scrollTo(tester, find.byKey(const Key('telemetry_toggle')));
      expect(find.textContaining('openrouteservice'), findsOneWidget);
      expect(find.textContaining('flüchtig'), findsNothing);
      expect(find.textContaining('Supabase, Irland'), findsOneWidget);
      expect(find.textContaining('eigenen Server'), findsNothing);
    }, only: find.ancestor(of: find.text('Standortdaten'), matching: find.byType(Card)));
  });

  testWidgets('Meine Orte: auch Start und Ziel gehen an openrouteservice', (tester) async {
    await onSmallPhone(
      tester,
      () => Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => showMyPlacesSheet(c), child: const Text('auf')))),
      () async {
        await tester.tap(find.text('auf'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Suchtext, Start und Ziel'), findsOneWidget);
      },
    );
  });

  testWidgets('Preise teilen: nicht „anonym“ und kein Durchschnitt', (tester) async {
    final before = CommunityPriceService.api;
    CommunityPriceService.api = FakeCommunityApi();
    addTearDown(() => CommunityPriceService.api = before);
    await onSmallPhone(tester, () => const Scaffold(body: SingleChildScrollView(child: PriceSharingTile())), () async {
      expect(find.textContaining('anonym'), findsNothing);
      expect(find.textContaining('ohne deinen Namen in einen mittleren Preis'), findsOneWidget);
    });
  });

  testWidgets('Abschluss: Ersparnis steht als geplant da, nicht als erreicht', (tester) async {
    SharedPreferences.setMockInitialValues({
      'shopping_trip_v1': json.encode(ShoppingTrip(
        startedAt: DateTime(2026, 12, 30),
        stops: const [],
        plannedTotalCents: 14250,
        plannedSavingsCents: 12320,
      ).toJson()),
    });
    PreferencesStorage.simulateReload();
    await onSmallPhone(tester, () => const TripSummaryScreen(), () async {
      expect(find.text('Gespart'), findsNothing);
      expect(find.text('Geplante Ersparnis'), findsOneWidget);
      expect(find.text('gegenüber dem günstigsten einzelnen Markt'), findsOneWidget);
    });
  });

  testWidgets('Start: Einladung kommt von jedem Konto, nicht nur aus einem Haushalt', (tester) async {
    await onSmallPhone(tester, () => const OnboardingScreen(), () async {
      expect(find.textContaining('Haushalt'), findsNothing);
      expect(find.text('Für ein Konto brauchst du eine Einladung von jemandem, der Korbster nutzt.'), findsOneWidget);
    });
  });
}
