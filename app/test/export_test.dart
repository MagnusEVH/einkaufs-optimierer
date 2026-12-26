// Auszüge: Zeitraum, CSV (Excel, Formeln), PDF, „Meine Daten“ ohne Token,
// Bedienung im Ausgaben-Tab, Frage zur Nutzungsmessung.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:einkaufs_optimierer/core/models/purchase.dart';
import 'package:einkaufs_optimierer/core/services/catalog_service.dart';
import 'package:einkaufs_optimierer/core/services/data_export.dart';
import 'package:einkaufs_optimierer/core/services/expense_export.dart';
import 'package:einkaufs_optimierer/core/services/expense_service.dart';
import 'package:einkaufs_optimierer/core/services/expense_stats.dart';
import 'package:einkaufs_optimierer/core/services/file_saver/save_result.dart';
import 'package:einkaufs_optimierer/core/services/preferences_storage.dart';
import 'package:einkaufs_optimierer/core/services/telemetry.dart';
import 'package:einkaufs_optimierer/features/expenses/expenses_screen.dart';
import 'package:einkaufs_optimierer/features/export/export_sheet.dart';
import 'package:einkaufs_optimierer/features/profile/consent_prompt.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'expense_service_test.dart' show FakeRemote;

Purchase p(String id, DateTime day, List<PurchaseLine> lines,
        {String chain = 'rewe', String? merchant, int? total, String? household, String? paidBy, String? note}) =>
    Purchase(
      id: id,
      householdId: household,
      paidBy: paidBy,
      boughtOn: day,
      chain: chain,
      merchant: merchant,
      note: note,
      totalCents: total ?? lines.fold(0, (a, l) => a + l.lineCents),
      lines: lines,
      updatedAt: day,
    );

const milk = PurchaseLine(title: 'MILCH 🥛', lineCents: 198, quantity: 2, category: '11111111-0000-0000-0000-000000000002');

List<Purchase> sample() => [
      p('a', DateTime(2026, 11, 30), const [milk]),
      p('b', DateTime(2026, 12, 1), const [milk, PurchaseLine(title: 'PFAND', lineCents: 25, kind: LineKind.pfand)]),
      p('c', DateTime(2026, 12, 31), const [
        PurchaseLine(title: 'Super E10', lineCents: 6950, quantity: 41.4, unit: 'l', unitPriceMills: 1679, category: 'tanken'),
      ], chain: 'other', merchant: 'Tankstelle Müller; Nord'),
      p('d', DateTime(2027, 1, 1), const [milk]),
    ];

String csv(ExpenseReport r, {bool lines = true}) => utf8.decode(ExpenseCsv.build(r, withLines: lines).sublist(3));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => CatalogService.loadCatalog());
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PreferencesStorage.simulateReload();
    Telemetry.resetForTest();
  });

  test('Zeitraum: erster und letzter Tag zählen mit', () {
    final r = ExpenseReport(book: 'Meine Ausgaben', range: ExportRange.month(const Month(2026, 12)), purchases: sample());
    expect(r.purchases.map((x) => x.id), ['b', 'c']);
    expect(r.total, 198 + 25 + 6950);
    expect(r.fileName('pdf'), 'Ausgaben-Meine-Ausgaben-Dezember-2026.pdf');
    expect(ExpenseReport(book: 'x', range: ExportRange.year(2026), purchases: sample()).purchases.length, 3);
    expect(ExpenseReport(book: 'x', range: ExportRange.all, purchases: sample()).byMonth.length, 3);
    final noon = [p('n', DateTime(2026, 12, 31, 18, 30), const [milk])];
    expect(ExpenseReport(book: 'x', range: ExportRange.year(2026), purchases: noon).purchases.length, 1, reason: 'Uhrzeit egal');
  });

  test('CSV: BOM, Komma, Trennzeichen geschützt, Summe stimmt immer', () {
    final list = [...sample(), p('e', DateTime(2026, 12, 5), const [milk], total: 250), p('f', DateTime(2026, 12, 6), const [], total: 999)];
    final r = ExpenseReport(book: 'x', range: ExportRange.all, purchases: list);
    expect(ExpenseCsv.build(r).take(3), [0xEF, 0xBB, 0xBF]);
    final text = csv(r);
    expect(text, contains('"Tankstelle Müller; Nord";Super E10;41,4 l;Tanken;69,50'));
    int sum(String t, int col) => t.trim().split('\r\n').skip(1).fold(0, (a, row) {
          final cells = RegExp(r'"(?:[^"]|"")*"|[^;]+|(?<=;)(?=;|$)|^(?=;)').allMatches(row).map((m) => m[0]!).toList();
          return a + (double.parse(cells[col].replaceAll(',', '.')) * 100).round();
        });
    expect(sum(csv(r, lines: false), 2), r.total);
    expect(sum(text, 5), r.total, reason: 'auch mit Differenz und Beleg ohne Artikel');
  });

  test('CSV: Text, der wie eine Formel aussieht, wird entschärft, Minusbeträge bleiben Zahlen', () {
    final t = csv(ExpenseReport(book: 'x', range: ExportRange.all, purchases: [
      p('a', DateTime(2026, 12, 1), const [
        PurchaseLine(title: '=HYPERLINK("http://x")', lineCents: 100),
        PurchaseLine(title: 'Leergut', lineCents: -250, kind: LineKind.leergut),
      ]),
    ]));
    expect(t, contains('"\'=HYPERLINK(""http://x"")"'));
    expect(t, contains(';-2,50;'));
  });

  test('PDF: Gruppe mit Personen, viele Belege, leerer Zeitraum', () async {
    const people = {'p1': 'Magnus', 'p2': 'Mia'};
    final many = [
      for (var i = 0; i < 400; i++)
        p('$i', DateTime(2026, 1 + i % 12, 1 + i % 28), [
          milk,
          const PurchaseLine(title: 'Bananen', lineCents: 189, quantity: 1.26, unit: 'kg', unitPriceMills: 1500),
          const PurchaseLine(title: 'Leergut', lineCents: -75, kind: LineKind.leergut),
        ], chain: ['rewe', 'lidl', 'aldi_sued', 'dm'][i % 4], household: 'g', paidBy: i.isEven ? 'p1' : 'p2'),
    ];
    final r = ExpenseReport(
      book: 'WG Süd',
      range: ExportRange.year(2026),
      purchases: many,
      names: people,
      persons: const [PersonLine('Magnus', 62400, 60000), PersonLine('Mia', 62400, 64800)],
      createdAt: DateTime(2026, 12, 26),
    );
    final watch = Stopwatch()..start();
    final bytes = await ExpensePdf.build(r, withLines: true);
    debugPrint('400 Belege: ${bytes.length ~/ 1024} KB in ${watch.elapsedMilliseconds} ms');
    expect(latin1.decode(bytes.take(5).toList()), '%PDF-');
    final empty = await ExpensePdf.build(ExpenseReport(book: 'x', range: ExportRange.year(2020), purchases: many));
    expect(empty.length, greaterThan(1000));
    final out = Platform.environment['AUSZUG_DIR'];
    if (out != null) {
      File('$out/gruppe.pdf').writeAsBytesSync(await ExpensePdf.build(ExpenseReport(
          book: r.book, range: r.range, purchases: many.take(30), names: people, persons: r.persons), withLines: true));
    }
  });

  test('Meine Daten: Token und fremde Konten bleiben draußen, Serverfehler bricht ab', () async {
    SharedPreferences.setMockInitialValues({
      'shopping_list_v1': json.encode([{'raw_text': 'Milch'}]),
      'purchases_v1_local': json.encode([sample().first.toJson()]),
      'purchases_v1_fremdes-konto': json.encode([{'id': 'geheim-fremd'}]),
      'sb-abc-auth-token': '{"access_token":"GEHEIM"}',
      'is_admin_mode_unlocked': 'true',
    });
    PreferencesStorage.simulateReload();
    final local = await DataExport.load(now: DateTime(2026, 12, 26));
    final text = utf8.decode(local.toJsonFile());
    expect(text, contains('Milch'));
    expect(text, isNot(contains('GEHEIM')));
    expect(text, isNot(contains('geheim-fremd')));
    expect(json.decode(text), isNot(contains('im_konto')));
    expect((await local.toPdf()).length, greaterThan(1000));

    final full = await DataExport.load(server: () async => {
          'konto': {'email': 'a@b.de', 'angelegt_am': '2026-11-28T10:00:00Z'},
          'profil': {'display_name': 'Magnus', 'last_seen_on': '2026-12-26'},
          'gruppen': [{'id': 'g', 'name': 'WG', 'rolle': 'owner', 'dabei_seit': '2026-11-28T10:00:00Z'}],
          'einkaufsliste': [{'raw_text': 'Brot', 'household_id': 'g', 'checked_at': null}],
          'ausgaben': [sample()[1].toJson(), {'kaputt': true}],
          'gemerkte_angebote': [{'brand': 'Milka', 'product': '*', 'zip': '55411'}],
        });
    final pdf = await full.toPdf();
    expect(pdf.length, greaterThan(1000));
    final out = Platform.environment['AUSZUG_DIR'];
    if (out != null) File('$out/daten.pdf').writeAsBytesSync(pdf);
    await expectLater(DataExport.load(server: () async => throw Exception('offline')), throwsException);
  });

  Future<List<(String, String, int)>> pump(WidgetTester tester, SaveResult Function() result) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final saved = <(String, String, int)>[];
    exportSaveFile = (Uint8List b, String n, String m) async {
      saved.add((n, m, b.length));
      return result();
    };
    final c = ProviderContainer(overrides: [expenseRemoteProvider.overrideWithValue(FakeRemote())]);
    addTearDown(c.dispose);
    await tester.runAsync(() async {
      await PreferencesStorage.saveJson('purchases_v1_local', sample().map((x) => x.toJson()).toList());
      c.read(expensesProvider);
      await c.read(expensesProvider.notifier).ready();
    });
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(home: ExpensesScreen(today: DateTime(2026, 12, 26))),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('expenses-export')));
    await tester.pumpAndSettle();
    return saved;
  }

  Future<void> go(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('export_go')));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 20));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    }
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('Ausgaben: Monat vorgewählt, Tabelle speichern schließt das Blatt', (tester) async {
    final saved = await pump(tester, () => SaveResult.done);
    expect(find.text('2 Belege, 71,73 €'), findsOneWidget);
    await tester.tap(find.byKey(const Key('export_range_all')));
    await tester.tap(find.text('Tabelle (Excel)'));
    await tester.pumpAndSettle();
    expect(find.textContaining('4 Belege'), findsOneWidget);
    await go(tester);
    expect(saved.single.$1, 'Ausgaben-Meine-Ausgaben-Gesamter-Zeitraum.csv');
    expect(find.byKey(const Key('export_go')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ausgaben: PDF, und ein zweiter Tipp, wenn der Browser ihn verlangt', (tester) async {
    var first = true;
    final saved = await pump(tester, () {
      final r = first ? SaveResult.needsTap : SaveResult.done;
      first = false;
      return r;
    });
    await go(tester);
    expect(find.text('Jetzt speichern'), findsOneWidget);
    await go(tester);
    expect(saved.length, 2);
    expect(saved.last.$2, 'application/pdf');
    expect(find.byKey(const Key('export_go')), findsNothing);
  });

  testWidgets('Nutzungsmessung: fragt einmal, Nein bleibt Nein', (tester) async {
    await tester.runAsync(Telemetry.init);
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (c) => TextButton(onPressed: () => askTelemetryConsent(c, force: true), child: const Text('los'))),
    ));
    await tester.tap(find.text('los'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('consent_no')), findsOneWidget, reason: 'Wegtippen ist keine Antwort');
    expect(tester.getSize(find.byKey(const Key('consent_no'))), tester.getSize(find.byKey(const Key('consent_yes'))));
    await tester.tap(find.byKey(const Key('consent_no')));
    await tester.pumpAndSettle();
    expect(Telemetry.enabled, isFalse);
    await tester.tap(find.text('los'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('consent_no')), findsNothing);
  });
}
