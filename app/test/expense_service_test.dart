// Ausgabenbuch Schritt A: Speicher mit Warteschlange (Fake-Server).

import 'dart:async';

import 'package:einkaufs_optimierer/core/models/purchase.dart';
import 'package:einkaufs_optimierer/core/services/expense_service.dart';
import 'package:einkaufs_optimierer/core/services/preferences_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeRemote implements ExpenseRemote {
  String? uid;
  bool offline = false;
  String? rejectWith;
  final rows = <String, Map<String, dynamic>>{};
  final changesCtrl = StreamController<void>.broadcast();
  int saves = 0;

  @override
  String? get userId => uid;
  @override
  Stream<void> get changes => changesCtrl.stream;

  void _net() {
    if (offline) throw Exception('offline');
  }

  @override
  Future<Map<String, dynamic>> save(Map<String, dynamic> p) async {
    _net();
    if (rejectWith != null) throw ExpenseRejected(rejectWith!);
    saves++;
    final row = {...p, 'owner_user': uid, 'created_by': uid, 'updated_by': uid, 'updated_at': DateTime(2026, 12, 2).toIso8601String()};
    rows[p['id'] as String] = row;
    return row;
  }

  @override
  Future<void> delete(String id) async {
    _net();
    rows.remove(id);
  }

  @override
  Future<List<Map<String, dynamic>>> fetchPersonal() async {
    _net();
    return rows.values.toList();
  }
}

Purchase _p(String id, int cents, {DateTime? day}) => Purchase(
      id: id,
      boughtOn: day ?? DateTime(2026, 12, 2),
      chain: 'rewe',
      totalCents: cents,
      lines: [PurchaseLine(title: 'MILCH', lineCents: cents)],
      updatedAt: DateTime(2026, 12, 2),
    );

void main() {
  late FakeRemote remote;
  late ProviderContainer c;

  Future<ExpensesController> start() async {
    c = ProviderContainer(overrides: [expenseRemoteProvider.overrideWithValue(remote)]);
    final ctrl = c.read(expensesProvider.notifier);
    await ctrl.ready();
    return ctrl;
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PreferencesStorage.simulateReload();
    remote = FakeRemote();
  });
  tearDown(() => c.dispose());

  test('Ohne Konto: sofort lokal, nichts geht zum Server, bleibt nach Neustart', () async {
    final ctrl = await start();
    await ctrl.save(_p('a1', 348));
    expect(c.read(expensesProvider).visible.single.sync, SyncState.pending);
    expect(remote.saves, 0);
    c.dispose();
    PreferencesStorage.simulateReload();
    await start();
    expect(c.read(expensesProvider).visible.single.totalCents, 348);
  });

  test('Beim Anmelden werden lokale Ausgaben ins Konto übernommen und hochgeladen', () async {
    final ctrl = await start();
    await ctrl.save(_p('a1', 348));
    remote.uid = 'u1';
    remote.changesCtrl.add(null);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await ctrl.ready();
    final s = c.read(expensesProvider);
    expect(s.visible.single.sync, SyncState.synced);
    expect(remote.rows.keys, ['a1']);
    expect(await PreferencesStorage.loadJson('purchases_v1_local'), isEmpty, reason: 'lokaler Topf geleert');
  });

  test('Mit Konto: gespeichert und synchron', () async {
    remote.uid = 'u1';
    final ctrl = await start();
    await ctrl.save(_p('a1', 100));
    expect(c.read(expensesProvider).visible.single.sync, SyncState.synced);
    expect(remote.saves, 1);
  });

  test('Offline: bleibt in der Warteschlange und geht beim nächsten Mal raus', () async {
    remote.uid = 'u1';
    remote.offline = true;
    final ctrl = await start();
    await ctrl.save(_p('a1', 100));
    expect(c.read(expensesProvider).visible.single.sync, SyncState.pending);
    remote.offline = false;
    await ctrl.sync();
    expect(c.read(expensesProvider).visible.single.sync, SyncState.synced);
  });

  test('Vom Server abgelehnt: bleibt sichtbar als „nicht gespeichert“, erneut senden geht', () async {
    remote.uid = 'u1';
    remote.rejectWith = 'Summe der Positionen passt nicht zum Endpreis';
    final ctrl = await start();
    await ctrl.save(_p('a1', 100));
    var s = c.read(expensesProvider);
    expect(s.visible.single.sync, SyncState.rejected);
    expect(s.visible.single.syncError, contains('Summe'));
    expect(s.unsaved, 1);
    // Weiteres Synchronisieren wirft ihn nicht weg
    await ctrl.sync();
    expect(c.read(expensesProvider).visible.length, 1);
    remote.rejectWith = null;
    await ctrl.retry('a1');
    s = c.read(expensesProvider);
    expect(s.visible.single.sync, SyncState.synced);
    expect(s.unsaved, 0);
  });

  test('Serverstand wird übernommen, anderswo gelöschte verschwinden', () async {
    remote.uid = 'u1';
    remote.rows['srv'] = {..._p('srv', 500).toServer(), 'owner_user': 'u1', 'updated_at': DateTime(2026, 12, 1).toIso8601String()};
    final ctrl = await start();
    expect(c.read(expensesProvider).visible.map((p) => p.id), ['srv']);
    remote.rows.clear();
    await ctrl.sync();
    expect(c.read(expensesProvider).visible, isEmpty);
  });

  test('Löschen: geht zum Server; nie hochgeladene verschwinden sofort', () async {
    remote.uid = 'u1';
    final ctrl = await start();
    await ctrl.save(_p('a1', 100));
    await ctrl.delete('a1');
    expect(c.read(expensesProvider).visible, isEmpty);
    expect(remote.rows, isEmpty);
    remote.uid = null;
    c.dispose();
    PreferencesStorage.simulateReload();
    final local = await start();
    await local.save(_p('b1', 50));
    await local.delete('b1');
    expect(c.read(expensesProvider).all, isEmpty);
  });

  test('Derselbe Einkauf zweimal gespeichert ergibt einen Eintrag', () async {
    final ctrl = await start();
    await ctrl.save(_p('a1', 100));
    await ctrl.save(_p('a1', 100));
    expect(c.read(expensesProvider).all.length, 1);
  });
}
