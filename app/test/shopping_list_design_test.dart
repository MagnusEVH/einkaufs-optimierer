// Oberfläche der Einkaufsliste: leer, lädt, gefüllt, Menge immer sichtbar,
// „Wie gewohnt“, schmale und breite Bildschirme.

import 'package:einkaufs_optimierer/core/services/catalog_service.dart';
import 'package:einkaufs_optimierer/core/services/list_sync.dart';
import 'package:einkaufs_optimierer/core/services/preferences_storage.dart';
import 'package:einkaufs_optimierer/core/theme/app_theme.dart';
import 'package:einkaufs_optimierer/features/shopping_list/list_header.dart';
import 'package:einkaufs_optimierer/features/shopping_list/shopping_list_controller.dart';
import 'package:einkaufs_optimierer/features/shopping_list/shopping_list_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _LoadingController extends ShoppingListController {
  @override
  Future<void> loadInitialItems() async => state = state.copyWith(isLoading: true);
}

class _FixedController extends ShoppingListController {
  final ShoppingListState fixed;
  _FixedController(this.fixed);
  @override
  Future<void> loadInitialItems() async => state = fixed;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Vorab in echter Zeit laden, sonst bleibt die Liste im Test beim Platzhalter
  setUpAll(CatalogService.loadCatalog);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PreferencesStorage.simulateReload();
    CatalogService.clearUsage();
  });

  Future<ProviderContainer> open(
    WidgetTester tester, {
    List<String> items = const [],
    Size size = const Size(390, 844),
    double scale = 1,
    double keyboard = 0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    addTearDown(tester.view.reset);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildAppTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        // Wie in der App: äußeres Gerüst macht der Tastatur Platz
        home: const Scaffold(body: ShoppingListScreen()),
      ),
    ));
    await tester.pumpAndSettle();
    final ctrl = container.read(shoppingListProvider.notifier)..clearList();
    for (final t in items.reversed) {
      ctrl.addItem(t);
    }
    await tester.pumpAndSettle();
    return container;
  }

  const many = [
    '500 ml Milch', '2 Packungen Eier', 'Brot', '500 g Tomaten', 'Bananen', '6 Äpfel', 'Zitronen', 'Kaffee',
    'Toilettenpapier', 'Spülmaschinentabs', 'Nürnberger Rostbratwürstchen', 'Omas Geheimtipp', 'Katzenfutter', 'Windeln', //
  ];

  testWidgets('leer: Begrüßung, Hinweis, Wie gewohnt, Einfügen; Planen gesperrt', (tester) async {
    await open(tester);
    expect(find.text('Was darf\nin den\nKorb?'), findsOneWidget);
    expect(find.textContaining('Deine Liste ist leer', findRichText: true), findsOneWidget);
    expect(find.text('Noch keine Angebote übernommen'), findsOneWidget);
    expect(find.text('Wie gewohnt'), findsOneWidget);
    expect(find.text('Zettel oder Liste einfügen'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Einkauf planen')).onPressed, isNull);
    expect(find.byKey(const Key('household_title')), findsNothing, reason: 'ohne Konto kein Haushalt');
  });

  testWidgets('Vorlesen: Ein einzelner Artikel bleibt ein eigener Knopf', (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester);
    await tester.enterText(find.byType(TextField), '500 ml Milch');
    await tester.pump();
    await tester.tap(find.byTooltip('Hinzufügen'));
    await tester.pumpAndSettle();
    for (final view in ['Kachel', 'Zeile']) {
      final node = find.semantics.byLabel(RegExp(r'^Milch, .*500 ml')).evaluate().single;
      expect(node.flagsCollection.isButton, isTrue, reason: view);
      expect(node.flagsCollection.isHeader, isFalse, reason: view);
      if (view == 'Zeile') break;
      await tester.tap(find.byTooltip('Als Liste anzeigen'));
      await tester.pumpAndSettle();
    }
    handle.dispose();
  });

  testWidgets('Laden: ruhiger Platzhalter, keine Begrüßung', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [shoppingListProvider.overrideWith((ref) => _LoadingController())],
      child: const MaterialApp(home: ShoppingListScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('list_loading')), findsOneWidget);
    expect(find.textContaining('Deine Liste ist leer', findRichText: true), findsNothing);
    expect(find.text('Wie gewohnt'), findsNothing);
  });

  testWidgets('„500 ml Milch“: Menge in Kachel und Zeile, Wahl der Ansicht bleibt', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), '500 ml Milch');
    await tester.pump();
    await tester.tap(find.byTooltip('Hinzufügen'));
    await tester.pumpAndSettle();
    expect(find.text('Milch'), findsWidgets);
    expect(find.text('500 ml').hitTestable(), findsOneWidget);
    expect(tester.widget<ListHero>(find.byType(ListHero, skipOffstage: false)).visible, isFalse);
    expect(find.text('1 Artikel'), findsOneWidget);

    await tester.tap(find.byTooltip('Als Liste anzeigen'));
    await tester.pumpAndSettle();
    expect(find.text('500 ml').hitTestable(), findsOneWidget);
    expect(await PreferencesStorage.loadJson('list_view_tiles_v1'), isFalse);
  });

  testWidgets('Streifen der gemeinsamen Liste: offline, abgemeldet, übernehmen, abgelehnt', (tester) async {
    Future<void> show(ShoppingListState s) async {
      await tester.pumpWidget(ProviderScope(
        key: UniqueKey(),
        overrides: [shoppingListProvider.overrideWith((ref) => _FixedController(s))],
        child: const MaterialApp(home: ShoppingListScreen()),
      ));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sync_bar')), findsOneWidget);
    }

    await show(const ShoppingListState(shared: true, problem: SyncProblem.offline, pendingCount: 3));
    expect(find.text('Offline. 3 Änderungen warten und gehen raus, sobald wieder Netz da ist.'), findsOneWidget);
    expect(find.text('Erneut'), findsOneWidget);
    await show(const ShoppingListState(shared: true, problem: SyncProblem.signedOut));
    expect(find.text('Anmelden'), findsOneWidget);
    await show(const ShoppingListState(shared: true, importable: 6));
    expect(find.byKey(const Key('import_yes')), findsOneWidget);
    expect(find.byKey(const Key('import_no')), findsOneWidget);
    await show(const ShoppingListState(shared: true, errorMessage: 'Eine Änderung wurde vom Server abgelehnt: x'));
    expect(find.textContaining('abgelehnt'), findsOneWidget);
    await show(const ShoppingListState(shared: true, needsReload: true));
    expect(find.text('Es gibt eine neue Version. Bitte die App neu laden.'), findsOneWidget);
  });

  testWidgets('Zeile nach links wischen löscht', (tester) async {
    final c = await open(tester, items: ['Milch', 'Brot']);
    await tester.tap(find.byTooltip('Als Liste anzeigen'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Dismissible).first, const Offset(-380, 0));
    await tester.pumpAndSettle();
    expect(c.read(shoppingListProvider).items, hasLength(1));
  });

  testWidgets('Wie gewohnt: antippen fügt hinzu, danach Haken und kein zweites Mal', (tester) async {
    final c = await open(tester);
    await tester.tap(find.byKey(const Key('usual_Milch')));
    await tester.pumpAndSettle();
    expect(c.read(shoppingListProvider).items.map((i) => i.rawText), ['Milch']);
    await tester.tap(find.byKey(const Key('usual_Milch')), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(c.read(shoppingListProvider).items, hasLength(1));
  });

  testWidgets('Artikel-Blatt: Minus löscht nie, Schlüssel bleiben', (tester) async {
    final c = await open(tester, items: ['2x Milch']);
    await tester.tap(find.byKey(ValueKey(c.read(shoppingListProvider).items.single.id)));
    await tester.pumpAndSettle();
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const Key('amount_minus')));
      await tester.pumpAndSettle();
    }
    expect(c.read(shoppingListProvider).items, hasLength(1));
    expect(find.byKey(const Key('amount_unit_ml')), findsOneWidget);
    await tester.tap(find.byKey(const Key('item_done')));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('Liste leeren fragt nach', (tester) async {
    final c = await open(tester, items: ['Milch']);
    await tester.tap(find.byTooltip('Liste leeren'));
    await tester.pumpAndSettle();
    expect(find.text('Alle Artikel werden von der Liste entfernt.'), findsOneWidget);
    await tester.tap(find.text('Leeren'));
    await tester.pumpAndSettle();
    expect(c.read(shoppingListProvider).items, isEmpty);
    expect(find.text('Was darf\nin den\nKorb?'), findsOneWidget);
  });

  const cases = {
    '320 px': (Size(320, 640), 1.0, 0.0),
    '320 px, große Schrift': (Size(320, 640), 1.3, 0.0),
    '360 px, Tastatur offen': (Size(360, 600), 1.3, 300.0),
    'PC 1568 px': (Size(1568, 744), 1.0, 0.0),
  };
  cases.forEach((name, c) {
    testWidgets('$name: kein Überlauf, leer, Kacheln, Zeilen, Vorschläge, Blatt', (tester) async {
      final (size, scale, keyboard) = c;
      await open(tester, size: size, scale: scale, keyboard: keyboard);
      expect(tester.takeException(), isNull, reason: 'leer');
      final box = await open(tester, items: many, size: size, scale: scale, keyboard: keyboard);
      Future<void> scrollAll(String where) async {
        for (var i = 0; i < 12; i++) {
          await tester.drag(find.byType(CustomScrollView), const Offset(0, -150));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: where);
        }
      }

      await scrollAll('Kacheln');
      await tester.tap(find.byTooltip('Als Liste anzeigen'));
      await tester.pumpAndSettle();
      await scrollAll('Zeilen');
      await tester.enterText(find.byType(TextField), 'schoko');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Vorschläge');
      expect(find.byKey(const Key('suggestion_Schokolade')), findsOneWidget);
      box.read(shoppingListProvider.notifier).clearList();
      await tester.enterText(find.byType(TextField), 'schokolade');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('refine_Schokolade')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('refine_Schokolade')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Blatt');
      expect(find.byKey(const Key('item_done')).hitTestable(), findsOneWidget);
      await tester.tap(find.byKey(const Key('item_done')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Liste einfügen (Zettel, Notiz, Nachricht)'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, many.join('\n'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Einfügen');
      expect(find.text('${many.length} Artikel übernehmen').hitTestable(), findsOneWidget);
    });
  });
}
