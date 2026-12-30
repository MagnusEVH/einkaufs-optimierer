// Lehnt der Server eine Änderung oder ein Löschen ab, zählt der Beleg trotzdem
// genau einmal, und die eigene Änderung geht nicht still verloren.

import 'package:einkaufs_optimierer/core/models/purchase.dart';
import 'package:einkaufs_optimierer/core/services/expense_service.dart';
import 'package:einkaufs_optimierer/core/services/expense_stats.dart';
import 'package:einkaufs_optimierer/core/services/preferences_storage.dart';
import 'package:einkaufs_optimierer/core/services/split_calculator.dart';
import 'package:einkaufs_optimierer/features/expenses/expenses_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'expense_service_test.dart' show FakeRemote;

class _Remote extends FakeRemote {
  String? rejectDelete;

  @override
  Future<void> delete(String id) async {
    if (rejectDelete != null && !offline) throw ExpenseRejected(rejectDelete!);
    return super.delete(id);
  }
}

/// 30 € von Anna bezahlt, Anteil von Ben in Cent.
Purchase _p(int ben, {String title = 'EINKAUF', SyncState sync = SyncState.pending}) => Purchase(
      id: 'r1',
      householdId: 'g',
      paidBy: 'anna',
      boughtOn: DateTime(2026, 12, 2),
      chain: 'rewe',
      totalCents: 3000,
      weights: const {'anna': 1, 'ben': 1},
      shares: {'anna': 3000 - ben, 'ben': ben},
      splitVersion: 1,
      lines: [PurchaseLine(title: title, lineCents: 3000)],
      updatedAt: DateTime(2026, 12, 2),
      sync: sync,
    );

void main() {
  late _Remote remote;
  late ProviderContainer c;

  Future<ExpensesController> start() async {
    c = ProviderContainer(overrides: [expenseRemoteProvider.overrideWithValue(remote)]);
    final ctrl = c.read(expensesProvider.notifier);
    await ctrl.ready();
    return ctrl;
  }

  Future<ExpensesController> restart() {
    c.dispose();
    PreferencesStorage.simulateReload();
    return start();
  }

  List<Purchase> book() => c.read(expensesProvider).inBook('g');
  int ben() => -(SplitCalculator.balances(purchases: book(), settlements: const [])['ben'] ?? 0);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PreferencesStorage.simulateReload();
    remote = _Remote()..uid = 'u1';
  });
  tearDown(() => c.dispose());

  /// Beleg liegt auf dem Server (Ben 15 €), die Änderung auf 20 € wird abgelehnt.
  Future<ExpensesController> rejectedEdit() async {
    final ctrl = await start();
    await ctrl.save(_p(1500));
    remote.rejectWith = 'Abgelehnt';
    await ctrl.save(_p(2000));
    return ctrl;
  }

  test('Abgelehnte Änderung: ein Beleg, einfache Summe, eigene Fassung sichtbar', () async {
    final ctrl = await rejectedEdit();
    for (var i = 0; i < 3; i++) {
      expect(c.read(expensesProvider).all, hasLength(1));
      expect(ExpenseStats.total(book()), 3000);
      expect(ben(), 2000);
      expect(book().single.sync, SyncState.rejected);
      expect(book().single.syncError, 'Abgelehnt');
      await ctrl.sync();
    }
    await restart();
    expect(ExpenseStats.total(book()), 3000);
    expect(book().single.shares!['ben'], 2000);
  });

  test('Danach erneut senden: die eigene Fassung steht auf dem Server', () async {
    final ctrl = await rejectedEdit();
    remote.rejectWith = null;
    await ctrl.retry('r1');
    expect(book().single.sync, SyncState.synced);
    expect(remote.rows['r1']!['shares'], {'anna': 1000, 'ben': 2000});
    expect(ben(), 2000);
  });

  test('Schon doppelt gespeicherter Stand heilt beim Start, auch ohne Netz', () async {
    await PreferencesStorage.saveJson('purchases_v1_u1', [
      _p(2000, sync: SyncState.rejected).toJson(),
      _p(1500, sync: SyncState.synced).toJson(),
    ]);
    remote.offline = true;
    final ctrl = await start();
    expect(ExpenseStats.total(book()), 3000);
    expect(book().single.shares!['ben'], 2000);
    // Erneut senden schickt nur die eigene Fassung, nicht die alte hinterher
    remote.offline = false;
    await ctrl.retry('r1');
    expect(remote.saves, 1);
    expect(remote.rows['r1']!['shares'], {'anna': 1000, 'ben': 2000});
  });

  test('Abgelehntes Löschen: Beleg bleibt einmal stehen und sagt es', () async {
    final ctrl = await start();
    await ctrl.save(_p(1500));
    remote.rejectDelete = 'Nur Admins';
    await ctrl.delete('r1');
    for (var i = 0; i < 2; i++) {
      expect(c.read(expensesProvider).all, hasLength(1));
      expect(ExpenseStats.total(book()), 3000);
      expect(ben(), 1500);
      expect(book().single.sync, SyncState.rejected);
      expect(book().single.syncError, 'Nur Admins');
      await ctrl.sync();
    }
    await restart().then((x) => x.sync());
    expect(book().single.syncError, 'Nur Admins');
  });

  test('Abgelehntes Löschen erneut versuchen, behalten oder anderswo gelöscht', () async {
    Future<ExpensesController> failed() async {
      final ctrl = await start();
      remote.rejectDelete = null;
      await ctrl.save(_p(1500));
      remote.rejectDelete = 'Nur Admins';
      await ctrl.delete('r1');
      expect(c.read(expensesProvider).undeleted, 1);
      expect(c.read(expensesProvider).unsaved, 0);
      return ctrl;
    }

    var ctrl = await failed();
    remote.rejectDelete = null;
    await ctrl.retry('r1');
    expect(c.read(expensesProvider).all, isEmpty);
    expect(remote.rows, isEmpty);
    c.dispose();

    ctrl = await failed();
    await ctrl.discard('r1');
    expect(book().single.sync, SyncState.synced);
    expect(book().single.deleteFailed, isFalse);
    expect(remote.rows, hasLength(1));
    c.dispose();

    ctrl = await failed();
    remote.rows.clear();
    await ctrl.sync();
    expect(c.read(expensesProvider).all, isEmpty);
  });

  test('Nach abgelehntem Löschen ändern: speichert, löscht nicht', () async {
    final ctrl = await start();
    await ctrl.save(_p(1500));
    remote.rejectDelete = 'Nur Admins';
    await ctrl.delete('r1');
    await ctrl.save(book().single.copyWith(shares: {'anna': 1000, 'ben': 2000}));
    expect(book().single.sync, SyncState.synced);
    expect(book().single.deleteFailed, isFalse);
    expect(ben(), 2000);
  });

  test('Änderung verwerfen: Serverfassung gilt wieder, auch nach Neustart', () async {
    final ctrl = await rejectedEdit();
    expect(ctrl.serverVersion('r1')!.shares!['ben'], 1500);
    await ctrl.discard('r1');
    expect(ben(), 1500);
    expect(c.read(expensesProvider).unsaved, 0);
    remote.offline = true;
    await restart();
    expect(ben(), 1500);
  });

  test('Neuer Beleg abgelehnt: nichts zum Verwerfen, bleibt stehen', () async {
    remote.rejectWith = 'Abgelehnt';
    final ctrl = await start();
    await ctrl.save(_p(1500));
    expect(ctrl.serverVersion('r1'), isNull);
    await ctrl.discard('r1');
    expect(book().single.sync, SyncState.rejected);
  });

  testWidgets('Beleg zeigt Grund und alte Fassung, Verwerfen fragt nach (320 Punkt, 135 % Schrift)', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Purchase own(int ben) => _p(ben).copyWith(householdId: null, paidBy: null, shares: null, weights: null);
    late ExpensesController ctrl;
    await tester.runAsync(() async {
      ctrl = await start();
      await ctrl.save(own(1500));
      remote.rejectWith = 'Abgelehnt';
      await ctrl.save(own(1500).copyWith(totalCents: 4500, lines: const [PurchaseLine(title: 'NEU', lineCents: 4500)]));
    });
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        builder: (context, child) =>
            MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.35)), child: child!),
        home: const PurchaseDetailScreen(purchaseId: 'r1'),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('Nicht gespeichert: Abgelehnt'), findsOneWidget);
    expect(find.textContaining('alte Fassung über 30,00'), findsOneWidget);
    expect(find.text('NEU'), findsOneWidget);
    await tester.tap(find.byKey(const Key('purchase-discard')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verwerfen'));
    await tester.pumpAndSettle();
    expect(find.text('EINKAUF'), findsOneWidget);
    expect(find.byKey(const Key('purchase-retry')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
