// Ausgabenbuch Schritt A: Bildschirm „Ausgaben“ (G6) und Schalter beim Bon (G7).

import 'dart:convert';

import 'package:einkaufs_optimierer/core/models/purchase.dart';
import 'package:einkaufs_optimierer/core/services/catalog_service.dart';
import 'package:einkaufs_optimierer/core/services/expense_service.dart';
import 'package:einkaufs_optimierer/core/services/expense_stats.dart';
import 'package:einkaufs_optimierer/core/services/offer_import_service.dart';
import 'package:einkaufs_optimierer/core/services/preferences_storage.dart';
import 'package:einkaufs_optimierer/features/expenses/expenses_screen.dart';
import 'package:einkaufs_optimierer/features/wallet/import_offers_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'expense_service_test.dart' show FakeRemote;

Purchase _p(String id, String chain, DateTime day, List<PurchaseLine> lines) => Purchase(
      id: id,
      boughtOn: day,
      chain: chain,
      totalCents: lines.fold(0, (a, l) => a + l.lineCents),
      lines: lines,
      updatedAt: day,
    );

const _milk = '11111111-0000-0000-0000-000000000002'; // Molkerei & Eier (Katalog)

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await CatalogService.loadCatalog();
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PreferencesStorage.simulateReload();
  });

  group('Auswertung', () {
    final dec = [
      _p('a', 'rewe', DateTime(2026, 12, 2), const [
        PurchaseLine(title: 'MILCH', lineCents: 198, category: _milk),
        PurchaseLine(title: 'PFAND', lineCents: 25, kind: LineKind.pfand),
      ]),
      _p('b', 'edeka', DateTime(2026, 12, 9), const [PurchaseLine(title: 'KAESE', lineCents: 500, category: _milk)]),
    ];
    test('Warengruppen und Märkte ergeben die Monatssumme', () {
      final total = ExpenseStats.total(dec);
      expect(total, 723);
      expect(ExpenseStats.byCategory(dec).fold<int>(0, (a, s) => a + s.cents), total);
      expect(ExpenseStats.byChain(dec).map((s) => s.label), ['EDEKA', 'REWE']);
      expect(ExpenseStats.byCategory(dec).map((s) => s.label), ['Molkerei & Eier', ExpenseStats.otherLabel]);
      final weeks = ExpenseStats.byWeek(dec, const Month(2026, 12));
      expect(weeks.length, 5);
      expect(weeks[0].cents, 223);
      expect(weeks[1].cents, 500);
    });
    test('Monate wechseln über den Jahreswechsel', () {
      expect(const Month(2026, 1).previous, const Month(2025, 12));
      expect(const Month(2026, 12).next, const Month(2027, 1));
    });
  });

  Future<ProviderContainer> pumpScreen(WidgetTester tester, Widget child, {List<Purchase> seed = const []}) async {
    final remote = FakeRemote();
    final c = ProviderContainer(overrides: [expenseRemoteProvider.overrideWithValue(remote)]);
    addTearDown(c.dispose);
    await tester.runAsync(() async {
      final ctrl = c.read(expensesProvider.notifier);
      await ctrl.ready();
      for (final p in seed) {
        await ctrl.save(p);
      }
    });
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: MaterialApp(home: child)));
    await tester.pumpAndSettle();
    return c;
  }

  testWidgets('G6 Monat: Summe, Vormonat, Markt, Warengruppe, Belege, Wechsel, Löschen', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c2 = await pumpScreen(tester, ExpensesScreen(today: DateTime(2026, 12, 15)), seed: [
      _p('a', 'rewe', DateTime(2026, 12, 2), const [
        PurchaseLine(title: 'MILCH', lineCents: 198, category: _milk),
        PurchaseLine(title: 'PFAND', lineCents: 25, kind: LineKind.pfand),
      ]),
      _p('b', 'rewe', DateTime(2026, 11, 20), const [PurchaseLine(title: 'BROT', lineCents: 150)]),
    ]);

    expect(find.text('Dezember 2026'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('month-total'))).data, '2,23 €');
    expect(tester.widget<Text>(find.byKey(const Key('month-compare'))).data, '1 Einkauf · +0,73 € gegenüber November');
    expect(find.byKey(const Key('month-trend')), findsOneWidget);
    expect(find.text('Nach Markt'), findsOneWidget);
    expect(find.text('Molkerei & Eier'), findsOneWidget);
    expect(find.text(ExpenseStats.otherLabel), findsOneWidget);
    expect(find.textContaining('nur auf diesem Gerät'), findsOneWidget, reason: 'ohne Konto lokal');
    expect(find.byKey(const Key('month-next')), findsOneWidget);
    expect(tester.widget<IconButton>(find.byKey(const Key('month-next'))).onPressed, isNull, reason: 'keine Zukunft');

    await tester.tap(find.byKey(const Key('month-prev')));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('month-total'))).data, '1,50 €');

    await tester.tap(find.byKey(const Key('month-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('receipt-a')));
    await tester.pumpAndSettle();
    expect(find.text('MILCH'), findsOneWidget);
    expect(find.text('PFAND'), findsOneWidget);

    await tester.tap(find.byKey(const Key('purchase-delete')));
    await tester.pumpAndSettle();
    expect(find.text('Beleg löschen?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Löschen'));
    await tester.pump(); // Dialog zu, Löschen startet
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(c2.read(expensesProvider).visible.map((p) => p.id), ['b'], reason: 'nur der Dezember-Beleg ist weg');
    expect(find.text('In diesem Monat noch keine Ausgaben.'), findsOneWidget);
  });

  ImportBatch batch() {
    final p = {
      'v': 1, 'kind': 'receipt', 'chain': 'rewe', 'source_url': 'kassenbon', 'captured_at': '2026-12-02T18:00:00Z',
      'valid_from': '2026-12-02', 'valid_to': '2026-12-02', 'valid_guessed': false, 'loyalty': {'detected': false},
      'offers': [{'title': 'JA! H-MILCH 1,5%', 'price_cents': 99}],
      'receipt': {'v': 2, 'total_cents': 223, 'lines': [
        {'title': 'JA! H-MILCH 1,5%', 'line_cents': 198, 'quantity': 2, 'kind': 'artikel'},
        {'title': 'PFAND', 'line_cents': 25, 'quantity': 1, 'kind': 'pfand'},
      ]},
    };
    return OfferImportService.parsePayload(base64Url.encode(utf8.encode(json.encode(p))))!;
  }

  testWidgets('G7 Schalter an (Standard): Bon wird zur Ausgabe', (tester) async {
    final c = await pumpScreen(tester, ImportOffersScreen(batch: batch()));
    expect(tester.widget<SwitchListTile>(find.byKey(const Key('as-expense'))).value, isTrue);
    expect(find.textContaining('Endpreis 2,23 €'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byType(FilledButton));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    final saved = c.read(expensesProvider).visible;
    expect(saved.single.totalCents, 223);
  });

  testWidgets('G7 Schalter aus: keine Ausgabe, Einstellung gemerkt', (tester) async {
    final c = await pumpScreen(tester, ImportOffersScreen(batch: batch()));
    await tester.tap(find.byKey(const Key('as-expense')));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.byType(FilledButton));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    expect(c.read(expensesProvider).visible, isEmpty);
    expect(await tester.runAsync(ExpenseSettings.autoSave), isFalse);
  });
}
