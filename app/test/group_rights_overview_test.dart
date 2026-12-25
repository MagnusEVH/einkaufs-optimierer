// Gruppenrechte (Owner schaltet „nur Admins“) und Gruppenübersicht mit Ring.

import 'package:einkaufs_optimierer/core/models/purchase.dart';
import 'package:einkaufs_optimierer/core/services/expense_rights.dart';
import 'package:einkaufs_optimierer/core/services/expense_stats.dart';
import 'package:einkaufs_optimierer/core/services/household_service.dart';
import 'package:einkaufs_optimierer/core/services/participant_service.dart';
import 'package:einkaufs_optimierer/core/services/settlement_service.dart';
import 'package:einkaufs_optimierer/features/expenses/group_balance.dart';
import 'package:einkaufs_optimierer/features/expenses/group_overview.dart';
import 'package:einkaufs_optimierer/features/expenses/split_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _hh = 'hh-1';
const _anna = 'p-anna', _ben = 'p-ben', _carl = 'p-carl';

const _people = [
  Participant(id: _anna, householdId: _hh, name: 'Anna', userId: 'u-anna', isMe: true),
  Participant(id: _ben, householdId: _hh, name: 'Ben', userId: 'u-ben'),
  Participant(id: _carl, householdId: _hh, name: 'Carl', userId: 'u-carl'),
];

const _member = Household(id: _hh, name: 'WG', myRole: HouseholdRole.member, expenseMode: ExpenseMode.admins);
const _admin = Household(id: _hh, name: 'WG', myRole: HouseholdRole.member, amAdmin: true, expenseMode: ExpenseMode.admins);
const _owner = Household(id: _hh, name: 'WG', myRole: HouseholdRole.owner, expenseMode: ExpenseMode.admins);
const _open = Household(id: _hh, name: 'WG', myRole: HouseholdRole.member);

Purchase _buy(String id, int cents, String paidBy, Map<String, int> shares, {DateTime? day, String? createdBy}) => Purchase(
      id: id,
      householdId: _hh,
      paidBy: paidBy,
      boughtOn: day ?? DateTime(2026, 12, 10),
      chain: 'rewe',
      totalCents: cents,
      lines: [PurchaseLine(title: 'Einkauf', lineCents: cents)],
      shares: shares,
      createdBy: createdBy,
      updatedAt: day ?? DateTime(2026, 12, 10),
    );

class _Parts implements ParticipantApi {
  @override
  String? get userId => 'u-anna';
  @override
  Future<List<Map<String, dynamic>>> fetch(String householdId) async => [
        for (final p in _people) {'id': p.id, 'household_id': _hh, 'user_id': p.userId, 'display_name': p.name}
      ];
}

class _Settle implements SettlementRemote {
  @override
  String? get userId => 'u-anna';
  @override
  Future<List<Map<String, dynamic>>> fetch(String householdId) async => const [];
  @override
  Future<Map<String, dynamic>> save(Map<String, dynamic> s) async => s;
  @override
  Future<void> delete(String id) async {}
}

void main() {
  group('Rechte', () {
    test('Modus „alle“: jeder darf alles, Owner zählt als Admin', () {
      expect(_open.canManageExpenses, isTrue);
      expect(_owner.isAdmin, isTrue);
      expect(_member.isAdmin, isFalse);
      expect(_admin.isAdmin, isTrue);
    });

    test('Modus „nur Admins“: Mitglied nur eigene Bons, Admin alle', () {
      final foreign = _buy('a', 100, _ben, const {}, createdBy: 'u-ben');
      final own = _buy('b', 100, _anna, const {}, createdBy: 'u-anna');
      expect(ExpenseRights.canChoosePayer(_member), isFalse);
      expect(ExpenseRights.canEditPurchase(_member, foreign, 'u-anna'), isFalse);
      expect(ExpenseRights.canEditPurchase(_member, own, 'u-anna'), isTrue);
      expect(ExpenseRights.canEditPurchase(_admin, foreign, 'u-anna'), isTrue);
      expect(ExpenseRights.canChoosePayer(_owner), isTrue);
    });

    test('Ausgleich: nur Beteiligte oder Admins, unabhängig vom Modus', () {
      expect(ExpenseRights.canSettle(_open, _anna, _ben, _carl), isFalse);
      expect(ExpenseRights.canSettle(_open, _anna, _ben, _anna), isTrue);
      expect(ExpenseRights.canSettle(_admin, _anna, _ben, _carl), isTrue);
    });
  });

  group('Übersicht', () {
    test('bezahlt und Anteil je Person, Farben fest nach ID', () {
      final t = groupTotals([
        _buy('1', 3000, _anna, const {_anna: 1000, _ben: 1000, _carl: 1000}),
        _buy('2', 900, _ben, const {_anna: 450, _ben: 450}),
      ]);
      final byId = {for (final x in t) x.id: x};
      expect(byId[_anna]!.paid, 3000);
      expect(byId[_anna]!.share, 1450);
      expect(byId[_ben]!.paid, 900);
      expect(byId[_carl]!.paid, 0);
      expect(byId[_carl]!.share, 1000);
      final a = personColors([_carl, _anna, _ben]);
      final b = personColors([_ben, _anna, _carl]);
      expect(a, b, reason: 'Farbe hängt an der Person, nicht an der Reihenfolge');
      expect(a[_anna], kPersonColors[0]);
    });

    testWidgets('Ring, Zeilen, Monat und Gesamt, Antippen zeigt Betrag', (tester) async {
      final c = ProviderContainer(overrides: [participantApiProvider.overrideWithValue(_Parts())]);
      addTearDown(c.dispose);
      final buys = [
        _buy('1', 3000, _anna, const {_anna: 1500, _ben: 1500}),
        _buy('2', 1000, _ben, const {_anna: 500, _ben: 500}, day: DateTime(2026, 11, 3)),
      ];
      await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: GroupOverviewCard(householdId: _hh, purchases: buys, month: Month.of(DateTime(2026, 12, 20)))),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      // Dezember: nur Annas Einkauf
      expect(find.byKey(const Key('overview-center')), findsOneWidget);
      expect(find.text('30,00 €'), findsOneWidget);
      expect(find.text('bezahlt 30,00 €'), findsOneWidget);
      await tester.tap(find.text('Gesamt'));
      await tester.pumpAndSettle();
      expect(find.text('40,00 €'), findsOneWidget);
      await tester.tap(find.byKey(const Key('overview-row-$_ben')));
      await tester.pumpAndSettle();
      expect(find.text('Ben'), findsWidgets);
      expect(tester.widget<Text>(find.byKey(const Key('overview-center'))).data, '10,00 €');
    });
  });

  group('Oberfläche nach Rechten', () {
    testWidgets('Aufteilen ohne Zahlerwahl: nur ich als Zahler', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: SplitScreen(purchase: _buy('1', 900, _anna, const {}), participants: _people, paidBy: _anna, canChoosePayer: false),
      ));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('paid-by-$_anna')), findsOneWidget);
      expect(find.byKey(const Key('paid-by-$_ben')), findsNothing);
      expect(find.textContaining('nur Admins'), findsOneWidget);
    });

    testWidgets('Ausgleich: „Erledigt“ nur bei eigener Beteiligung', (tester) async {
      final c = ProviderContainer(overrides: [
        participantApiProvider.overrideWithValue(_Parts()),
        settlementRemoteProvider.overrideWithValue(_Settle()),
      ]);
      addTearDown(c.dispose);
      // Ben zahlt 30 € für Ben und Carl: Carl schuldet Ben 15 €, Anna ist unbeteiligt
      final buys = [_buy('1', 3000, _ben, const {_ben: 1500, _carl: 1500})];
      await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: GroupBalanceCard(householdId: _hh, purchases: buys, household: _member)))),
      ));
      await tester.pumpAndSettle();
      final done = tester.widget<TextButton>(
        find.descendant(of: find.byKey(const Key('transfer-$_carl-$_ben')), matching: find.byType(TextButton)),
      );
      expect(done.onPressed, isNull);
    });
  });
}
