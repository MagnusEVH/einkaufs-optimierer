// Ausgleich nicht doppelt eintragen: Zwei Personen tippen für dieselbe Schuld
// „Erledigt“. Vor dem Eintragen zählt der aktuelle Stand vom Server.

import 'dart:async';

import 'package:einkaufs_optimierer/core/models/purchase.dart';
import 'package:einkaufs_optimierer/core/services/expense_service.dart';
import 'package:einkaufs_optimierer/core/services/participant_service.dart';
import 'package:einkaufs_optimierer/core/services/preferences_storage.dart';
import 'package:einkaufs_optimierer/core/services/settlement_service.dart';
import 'package:einkaufs_optimierer/features/expenses/group_balance.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'expense_service_test.dart' show FakeRemote;

const _hh = 'hh-1';
const _anna = 'p-anna', _ben = 'p-ben';

/// Server, den zwei Handys teilen.
class _Server implements SettlementRemote {
  final rows = <Map<String, dynamic>>[];
  bool offline = false;
  int saveCalls = 0;
  Completer<void>? holdSave;

  @override
  String? get userId => 'u-anna';

  @override
  Future<List<Map<String, dynamic>>> fetch(String householdId) async {
    if (offline) throw Exception('kein Netz');
    return [...rows];
  }

  @override
  Future<Map<String, dynamic>> save(Map<String, dynamic> s) async {
    if (offline) throw Exception('kein Netz');
    saveCalls++;
    await holdSave?.future;
    rows.insert(0, s);
    return s;
  }

  @override
  Future<void> delete(String id) async => rows.removeWhere((r) => r['id'] == id);

  /// Ausgleich, den das andere Handy eingetragen hat.
  void other(int cents, {String from = _ben, String to = _anna}) => rows.insert(0, {
        'id': 'anderes-handy-${rows.length}',
        'household_id': _hh,
        'from_participant': from,
        'to_participant': to,
        'amount_cents': cents,
        'settled_on': '2026-12-29',
      });

  int get sum => rows.fold(0, (a, r) => a + (r['amount_cents'] as int));
}

class _People implements ParticipantApi {
  @override
  String? get userId => 'u-anna';
  @override
  Future<List<Map<String, dynamic>>> fetch(String householdId) async => [
        {'id': _anna, 'household_id': _hh, 'user_id': 'u-anna', 'display_name': 'Anna'},
        {'id': _ben, 'household_id': _hh, 'user_id': 'u-ben', 'display_name': 'Ben'},
      ];
}

/// Anna hat bezahlt, Ben schuldet ihr [benOwes].
Purchase _buy(int benOwes, {String id = 'buy-1'}) => Purchase(
      id: id,
      householdId: _hh,
      paidBy: _anna,
      boughtOn: DateTime(2026, 12, 20),
      chain: 'rewe',
      totalCents: benOwes * 2,
      lines: [PurchaseLine(title: 'Einkauf', lineCents: benOwes * 2)],
      shares: {_anna: benOwes, _ben: benOwes},
      updatedAt: DateTime(2026, 12, 20),
    );

Widget _app(_Server server, Widget card) => ProviderScope(
      overrides: [
        participantApiProvider.overrideWithValue(_People()),
        settlementRemoteProvider.overrideWithValue(server),
      ],
      child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: card))),
    );

Future<void> _open(WidgetTester tester, _Server server) async {
  await tester.pumpWidget(_app(server, GroupBalanceCard(householdId: _hh, purchases: [_buy(2340)])));
  await tester.pumpAndSettle();
}

Future<void> _done(WidgetTester tester) async {
  await tester.tap(find.text('Erledigt'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Eintragen'));
  await tester.pumpAndSettle();
}

Future<void> _byHand(WidgetTester tester, String amount) async {
  await tester.tap(find.byKey(const Key('settlement-add')));
  await tester.pumpAndSettle();
  // Vorbelegt ist Anna → Ben, gezahlt hat Ben
  await tester.tap(find.byKey(const Key('settle-from')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Ben').last);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('settle-to')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Anna (ich)').last);
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('settle-amount')), amount);
  await tester.pump();
  await tester.tap(find.byKey(const Key('settle-save')));
  await tester.pumpAndSettle();
}

void main() {
  test('syncedBook holt neue Belege der Gruppe, ohne Netz gilt der bekannte Stand', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    PreferencesStorage.simulateReload();
    final remote = FakeRemote()..uid = 'u-anna';
    final c = ProviderContainer(overrides: [expenseRemoteProvider.overrideWithValue(remote)]);
    addTearDown(c.dispose);
    final expenses = c.read(expensesProvider.notifier);
    await expenses.ready();
    expect(await expenses.syncedBook(_hh), isEmpty);
    remote.rows['buy-1'] = {..._buy(2340).toServer(), 'updated_at': '2026-12-20T10:00:00Z'};
    expect(await expenses.syncedBook(_hh), hasLength(1));
    remote.offline = true;
    expect(await expenses.syncedBook(_hh), hasLength(1));
  });

  group('Erledigt', () {
    testWidgets('schon vom anderen Handy eingetragen: nicht noch einmal, kurz Bescheid', (tester) async {
      final server = _Server();
      await _open(tester, server);
      server.other(2340);
      await _done(tester);
      expect(server.sum, 2340);
      expect(find.textContaining('schon ausgeglichen'), findsOneWidget);
      expect(find.byKey(const Key('group-settled')), findsOneWidget, reason: 'Die Karte zeigt den neuen Stand');
    });

    testWidgets('teilweise bezahlt: nichts eintragen, Rest zeigen, danach geht der Rest', (tester) async {
      final server = _Server();
      await _open(tester, server);
      server.other(1000);
      await _done(tester);
      expect(server.sum, 1000);
      expect(find.textContaining('Offen sind noch 13,40 €'), findsOneWidget);
      await _done(tester);
      expect(server.sum, 2340);
    });

    testWidgets('Belege haben sich geändert: es zählt der frische Stand', (tester) async {
      final server = _Server();
      await tester.pumpWidget(_app(
        server,
        GroupBalanceCard(householdId: _hh, purchases: [_buy(2340)], reloadPurchases: () async => [_buy(500)]),
      ));
      await tester.pumpAndSettle();
      await _done(tester);
      expect(server.rows, isEmpty);
      expect(find.textContaining('Offen sind noch 5,00 €'), findsOneWidget);
    });

    testWidgets('bezahlt, danach kam ein neuer Bon: trotzdem nicht doppelt', (tester) async {
      final server = _Server();
      await tester.pumpWidget(_app(
        server,
        GroupBalanceCard(
          householdId: _hh,
          purchases: [_buy(2340)],
          reloadPurchases: () async => [_buy(2340), _buy(3000, id: 'buy-2')],
        ),
      ));
      await tester.pumpAndSettle();
      server.other(2340);
      await _done(tester);
      expect(server.sum, 2340);
      expect(find.textContaining('23,40 € wurden gerade schon eingetragen'), findsOneWidget);
    });

    testWidgets('unverändert: wird eingetragen wie bisher', (tester) async {
      final server = _Server();
      await _open(tester, server);
      await _done(tester);
      expect(server.sum, 2340);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('ohne Netz: Meldung wie bisher, Salden bleiben stehen', (tester) async {
      final server = _Server();
      await _open(tester, server);
      server.offline = true;
      await _done(tester);
      expect(server.rows, isEmpty);
      expect(find.text('Keine Verbindung. Bitte später erneut versuchen.'), findsOneWidget);
      expect(find.text('schuldet 23,40 €'), findsOneWidget);
    });

    testWidgets('zweimal am selben Handy, während das erste Senden noch läuft', (tester) async {
      final server = _Server()..holdSave = Completer<void>();
      await _open(tester, server);
      await _done(tester);
      await _done(tester);
      server.holdSave!.complete();
      await tester.pumpAndSettle();
      expect(server.sum, 2340);
    });

    testWidgets('Seite während des Sendens verlassen: trotzdem gespeichert, kein Fehler', (tester) async {
      final server = _Server()..holdSave = Completer<void>();
      await _open(tester, server);
      await _done(tester);
      await tester.pumpWidget(_app(server, const SizedBox()));
      server.holdSave!.complete();
      await tester.pumpAndSettle();
      expect(server.sum, 2340);
      expect(find.byType(SnackBar), findsNothing);
    });
  });

  group('Ausgleich erfassen', () {
    testWidgets('gleicher Betrag kam gerade vom anderen Handy: einmal Bescheid', (tester) async {
      final server = _Server();
      await _open(tester, server);
      server.other(1000);
      await _byHand(tester, '10');
      expect(server.sum, 1000);
      expect(find.textContaining('10,00 € wurden gerade schon eingetragen'), findsOneWidget);
      // Wirklich zweimal 10 €: Der Stand ist jetzt bekannt, also geht es
      await _byHand(tester, '10');
      expect(server.sum, 2000);
    });

    testWidgets('andere Teilzahlung bleibt möglich, solange sie in die Schuld passt', (tester) async {
      final server = _Server();
      await _open(tester, server);
      server.other(1000);
      await _byHand(tester, '5');
      expect(server.sum, 1500);
    });

    testWidgets('Schuld inzwischen beglichen: Teilzahlung nicht eintragen', (tester) async {
      final server = _Server();
      await _open(tester, server);
      server.other(2340);
      await _byHand(tester, '5');
      expect(server.sum, 2340);
      expect(find.textContaining('schon ausgeglichen'), findsOneWidget);
    });

    testWidgets('bewusst mehr als die Schuld geht wie bisher', (tester) async {
      final server = _Server();
      await _open(tester, server);
      await _byHand(tester, '30');
      expect(server.sum, 3000);
    });
  });
}
