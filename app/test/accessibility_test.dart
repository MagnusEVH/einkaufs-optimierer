// Bedienungshilfe (VoiceOver/TalkBack): Sprache, Tipp-Aktionen, Namen von
// Tasten und Feldern, gewählter Vorschlag.

import 'dart:ui' show CheckedState;

import 'package:einkaufs_optimierer/core/models/item_amount.dart';
import 'package:einkaufs_optimierer/core/models/purchase.dart';
import 'package:einkaufs_optimierer/core/services/catalog_service.dart';
import 'package:einkaufs_optimierer/core/services/my_places_service.dart';
import 'package:einkaufs_optimierer/core/services/participant_service.dart';
import 'package:einkaufs_optimierer/core/services/preferences_storage.dart';
import 'package:einkaufs_optimierer/core/services/settlement_service.dart';
import 'package:einkaufs_optimierer/core/theme/app_theme.dart';
import 'package:einkaufs_optimierer/core/widgets/named_field.dart';
import 'package:einkaufs_optimierer/features/expenses/group_balance.dart';
import 'package:einkaufs_optimierer/features/expenses/split_screen.dart';
import 'package:einkaufs_optimierer/features/optimizer/optimizer_screen.dart';
import 'package:einkaufs_optimierer/features/optimizer/trip_mode_panel.dart';
import 'package:einkaufs_optimierer/features/shopping_list/amount_editor.dart';
import 'package:einkaufs_optimierer/features/shopping_list/list_header.dart';
import 'package:einkaufs_optimierer/features/shopping_list/shopping_list_controller.dart';
import 'package:einkaufs_optimierer/features/shopping_list/variant_picker.dart';
import 'package:einkaufs_optimierer/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _hh = 'hh-1', _anna = 'p-anna', _ben = 'p-ben', _carl = 'p-carl';
const _people = [
  Participant(id: _anna, householdId: _hh, name: 'Anna', userId: 'u-anna', isMe: true),
  Participant(id: _ben, householdId: _hh, name: 'Ben', userId: 'u-ben'),
  Participant(id: _carl, householdId: _hh, name: 'Carl', userId: 'u-carl'),
];

Purchase _buy() => Purchase(
      id: 'buy-1',
      householdId: _hh,
      paidBy: _anna,
      boughtOn: DateTime(2026, 12, 20),
      chain: 'rewe',
      totalCents: 900,
      lines: const [PurchaseLine(title: 'Brot', lineCents: 900)],
      shares: const {_anna: 300, _ben: 300, _carl: 300},
      updatedAt: DateTime(2026, 12, 20),
    );

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child)));

/// Doppeltippen der Bedienungshilfe, keine Berührung des Bildschirms.
void _activate(WidgetTester tester, Finder f) => tester.semantics.performAction(
      find.semantics.byLabel(tester.getSemantics(f).label),
      SemanticsAction.tap,
    );

/// Alle Beschriftungen, wie die Bedienungshilfe sie bekommt.
List<String> _labels(WidgetTester tester) {
  final out = <String>[];
  void visit(SemanticsNode n) {
    final d = n.getSemanticsData();
    out.add(d.label.isEmpty ? d.tooltip : d.label);
    n.visitChildren((c) {
      visit(c);
      return true;
    });
  }

  visit(tester.binding.rootPipelineOwner.semanticsOwner?.rootSemanticsNode ??
      tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!);
  return out;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(CatalogService.loadCatalog);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PreferencesStorage.simulateReload();
    MyPlacesService.reset();
  });

  testWidgets('App ist deutsch, auch auf einem englischen Gerät', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ProviderScope(child: EinkaufsOptimiererApp(showOnboarding: true)));
    await tester.pump();
    final context = tester.element(find.byType(Scaffold).first);
    expect(Localizations.localeOf(context).languageCode, 'de');
    final l = MaterialLocalizations.of(context);
    expect(l.showMenuTooltip, 'Menü anzeigen');
    expect(l.modalBarrierDismissLabel, 'Schließen');
    expect(l.cancelButtonLabel, 'Abbrechen');
  });

  testWidgets('Marke, Einheit und Schnellmenge reagieren auf die Bedienungshilfe', (tester) async {
    final handle = tester.ensureSemantics();
    var picked = 0;
    var amount = ItemAmount.none;
    await tester.pumpWidget(_app(StatefulBuilder(
      builder: (_, set) => Column(children: [
        ChoiceRow(key: const Key('row'), title: 'Leibniz', subtitle: null, price: null, selected: false, onTap: () => picked++),
        AmountEditor(amount: amount, suggested: AmountUnit.stk, onChanged: (a) => set(() => amount = a)),
      ]),
    )));
    _activate(tester, find.byKey(const Key('row')));
    expect(picked, 1);
    _activate(tester, find.byKey(const Key('amount_unit_kg')));
    await tester.pump();
    expect(amount.effectiveUnit, AmountUnit.kg);
    _activate(tester, find.byKey(const Key('amount_quick_kg_2')));
    await tester.pump();
    expect(amount, const ItemAmount(2, AmountUnit.kg));
    handle.dispose();
  });

  testWidgets('„Erledigt“ sagt, wer wem zahlt', (tester) async {
    final handle = tester.ensureSemantics();
    final c = ProviderContainer(overrides: [
      participantsProvider(_hh).overrideWith((ref) async => _people),
      settlementsProvider(_hh).overrideWith((ref) async => const []),
    ]);
    addTearDown(c.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: _app(GroupBalanceCard(householdId: _hh, purchases: [_buy()])),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Erledigt'), findsNWidgets(2), reason: 'sichtbar bleibt es kurz');
    final labels = _labels(tester);
    expect(labels, contains('Erledigt, Ben an Anna'));
    expect(labels, contains('Erledigt, Carl an Anna'));
    tester.semantics.performAction(find.semantics.byLabel('Erledigt, Ben an Anna'), SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(find.text('Als bezahlt eintragen?'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('Schlüssel: „Weniger“ und „Mehr“ nennen die Person', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(home: SplitScreen(purchase: _buy(), participants: _people, paidBy: _anna)));
    await tester.tap(find.byKey(const Key('split-weights')));
    await tester.pumpAndSettle();
    final labels = _labels(tester);
    for (final n in ['Anna', 'Ben', 'Carl']) {
      expect(labels, contains('Weniger für $n'));
      expect(labels, contains('Mehr für $n'));
    }
    handle.dispose();
  });

  testWidgets('Planung sagt an, welcher Vorschlag gewählt ist', (tester) async {
    final handle = tester.ensureSemantics();
    tester.view.physicalSize = const Size(390, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const MaterialApp(home: SizedBox())));
    final list = c.read(shoppingListProvider.notifier);
    for (final t in ['Milch', 'Butter', 'Bananen', 'Kaffee']) {
      list.addItem(t);
    }
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const MaterialApp(home: OptimizerResultScreen())));
    // Standort und Läden laden in echter Zeit
    for (var i = 0; i < 60 && find.text('Vorschläge').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(seconds: 1));
    }
    // Zweiter Vorschlag: einen Markt selbst wählen
    await tester.tap(find.text('Märkte selbst wählen'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CheckboxListTile).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();

    SemanticsData option(String title) => find.semantics.byLabel(RegExp('^$title')).evaluate().single.getSemanticsData();
    void expectChosen(String title, {required bool chosen}) {
      final f = option(title).flagsCollection;
      expect(f.isInMutuallyExclusiveGroup, isTrue, reason: title);
      expect(f.isChecked, chosen ? CheckedState.isTrue : CheckedState.isFalse, reason: title);
    }

    expectChosen('Deine Wahl', chosen: true);
    expectChosen('Empfohlen', chosen: false);
    expect(option('Empfohlen').label, contains('€'), reason: 'Preis gehört zur Ansage');
    tester.semantics.performAction(find.semantics.byLabel(RegExp('^Empfohlen')), SemanticsAction.tap);
    await tester.pumpAndSettle();
    expectChosen('Deine Wahl', chosen: false);
    expectChosen('Empfohlen', chosen: true);
    handle.dispose();
  });

  testWidgets('Eingabefeld der Liste behält seinen Namen', (tester) async {
    final handle = tester.ensureSemantics();
    final text = TextEditingController();
    final focus = FocusNode();
    addTearDown(text.dispose);
    addTearDown(focus.dispose);
    await tester.pumpWidget(_app(ListInput(controller: text, focusNode: focus, side: 16, onChanged: (_) {}, onSubmit: () {})));
    SemanticsData field() => tester.getSemantics(find.byType(EditableText)).getSemanticsData();
    expect(field().label, 'Was brauchst du?', reason: 'leer: einmal, nicht doppelt');
    // Derselbe Knoten, sonst baut der Browser das Feld beim ersten Zeichen neu
    // auf und verschluckt Buchstaben
    final id = tester.getSemantics(find.byType(EditableText)).id;
    await tester.enterText(find.byType(TextField), 'Milch');
    await tester.pumpAndSettle();
    expect(field().label, 'Was brauchst du?');
    expect(field().value, 'Milch');
    expect(tester.getSemantics(find.byType(EditableText)).id, id);
    handle.dispose();
  });

  testWidgets('Meine Orte: Feld behält seinen Namen, der Suchpfeil hat einen', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (c) => TextButton(onPressed: () => showMyPlacesSheet(c), child: const Text('auf'))),
    ));
    await tester.tap(find.text('auf'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Adresse suchen'), findsOneWidget);
    SemanticsData field() => tester.getSemantics(find.byType(EditableText)).getSemanticsData();
    expect(field().label, 'Adresse Zuhause suchen');
    await tester.enterText(find.byType(TextField), 'Bingen');
    await tester.pumpAndSettle();
    expect(field().label, 'Adresse Zuhause suchen');
    handle.dispose();
  });

  testWidgets('Stummer Platzhalter sieht aus wie hintText', (tester) async {
    for (final style in [null, const TextStyle(fontSize: 17, letterSpacing: 0, color: AppColors.slate)]) {
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Column(children: [
            TextField(key: const Key('alt'), decoration: InputDecoration(hintText: 'Hallo', hintStyle: style)),
            TextField(key: const Key('neu'), decoration: InputDecoration(hint: QuietHint('Hallo', style: style))),
          ]),
        ),
      ));
      await tester.pumpAndSettle();
      Finder hint(String k) => find.descendant(of: find.byKey(Key(k)), matching: find.text('Hallo'));
      RichText text(String k) => tester.widget(find.descendant(of: hint(k), matching: find.byType(RichText)));
      final (alt, neu) = (text('alt'), text('neu'));
      expect(neu.text.style, alt.text.style);
      expect((neu.maxLines, neu.overflow, neu.textAlign), (alt.maxLines, alt.overflow, alt.textAlign));
      expect(tester.getSize(find.byKey(const Key('neu'))), tester.getSize(find.byKey(const Key('alt'))));
      expect(tester.getTopLeft(hint('neu')) - tester.getTopLeft(find.byKey(const Key('neu'))),
          tester.getTopLeft(hint('alt')) - tester.getTopLeft(find.byKey(const Key('alt'))));
    }
  });
}
