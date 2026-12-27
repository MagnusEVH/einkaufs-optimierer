// Schritt B „Kosten teilen“: Aufteilen-Seite, Teilnehmer, Gruppen-Saldo,
// Abgleich holt Gruppenbelege, Tankbeleg in der Auswertung.

import 'package:einkaufs_optimierer/core/models/purchase.dart';
import 'package:einkaufs_optimierer/core/models/settlement.dart';
import 'package:einkaufs_optimierer/core/services/expense_service.dart';
import 'package:einkaufs_optimierer/core/services/expense_stats.dart';
import 'package:einkaufs_optimierer/core/services/participant_service.dart';
import 'package:einkaufs_optimierer/core/services/preferences_storage.dart';
import 'package:einkaufs_optimierer/core/services/settlement_service.dart';
import 'package:einkaufs_optimierer/core/services/split_calculator.dart';
import 'package:einkaufs_optimierer/features/expenses/group_balance.dart';
import 'package:einkaufs_optimierer/features/expenses/split_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'expense_service_test.dart' show FakeRemote;

const _hh = 'hh-1';
const _anna = 'p-anna', _ben = 'p-ben', _carl = 'p-carl', _lisa = 'p-lisa', _dora = 'p-dora';

final _people = [
  const Participant(id: _anna, householdId: _hh, name: 'Anna', userId: 'u-anna', isMe: true),
  const Participant(id: _ben, householdId: _hh, name: 'Ben Müller', userId: 'u-ben'),
  const Participant(id: _carl, householdId: _hh, name: 'Carl', userId: 'u-carl'),
  Participant(id: _lisa, householdId: _hh, name: 'Lisa', userId: 'u-lisa', leftAt: DateTime(2026, 11, 1)),
];

/// Konto gelöscht: Der Server leert user_id, left_at bleibt leer.
final _doraGone = Participant.fromJson(
  const {'id': _dora, 'household_id': _hh, 'user_id': null, 'display_name': 'Dora', 'left_at': null},
  me: 'u-anna',
);
final _withDora = [..._people, _doraGone];

/// 40 € von Dora bezahlt, je 10 € für vier, vor dem Löschen gespeichert.
Purchase _oldWithDora() => Purchase.fromJson({
      ..._buy([_l('Einkauf', 4000)], id: 'alt', paidBy: _dora, shares: {_anna: 1000, _ben: 1000, _carl: 1000, _dora: 1000}).toServer(),
      'weights': {_anna: 1, _ben: 1, _carl: 1, _dora: 1},
      'created_by': null, // Dora hat ihn eingetragen, auch das leert der Server
      'updated_at': '2026-12-20T10:00:00Z',
    }, sync: SyncState.synced);

PurchaseLine _l(String title, int cents, {String kind = LineKind.artikel, Set<String> who = const {}}) =>
    PurchaseLine(title: title, lineCents: cents, kind: kind, forParticipants: who);

Purchase _buy(List<PurchaseLine> lines, {String id = 'buy-1', String? paidBy, Map<String, int>? shares}) => Purchase(
      id: id,
      householdId: _hh,
      paidBy: paidBy,
      boughtOn: DateTime(2026, 12, 20),
      chain: 'rewe',
      totalCents: lines.fold(0, (a, l) => a + l.lineCents),
      lines: lines,
      shares: shares,
      updatedAt: DateTime(2026, 12, 20),
    );

class _FakeSettlements implements SettlementRemote {
  final rows = <Map<String, dynamic>>[];
  @override
  String? get userId => 'u-anna';
  @override
  Future<List<Map<String, dynamic>>> fetch(String householdId) async => [...rows];
  @override
  Future<Map<String, dynamic>> save(Map<String, dynamic> s) async {
    rows.add(s);
    return s;
  }

  @override
  Future<void> delete(String id) async => rows.removeWhere((r) => r['id'] == id);
}

class _FakeParticipants implements ParticipantApi {
  final List<Participant>? people;
  _FakeParticipants([this.people]);
  @override
  String? get userId => 'u-anna';
  @override
  Future<List<Map<String, dynamic>>> fetch(String householdId) async => [
        for (final p in people ?? _people)
          {
            'id': p.id,
            'household_id': p.householdId,
            'user_id': p.userId,
            'display_name': p.name,
            'left_at': p.leftAt?.toIso8601String(),
          }
      ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PreferencesStorage.simulateReload();
  });

  group('Teilnehmer', () {
    test('Kürzel, Ehemalige, Reihenfolge (ich zuerst, Ehemalige zuletzt)', () {
      expect(_people[1].initials, 'BM');
      expect(_people[0].initials, 'AN');
      expect(_people[3].label, 'Lisa (ehemaliges Mitglied)');
      final sorted = sortParticipants([_people[3], _people[2], _people[1], _people[0]]);
      expect(sorted.map((p) => p.id), [_anna, _ben, _carl, _lisa]);
    });

    test('aus Serverzeile, ich erkannt', () {
      final p = Participant.fromJson({'id': 'x', 'household_id': _hh, 'user_id': 'u1', 'display_name': ' '}, me: 'u1');
      expect(p.isMe, isTrue);
      expect(p.name, 'Unbekannt');
    });
  });

  group('applySplit', () {
    test('Ehemalige zählen nicht mit, Summe stimmt, Zuordnung bleibt', () {
      final p = applySplit(
        _buy([_l('Rasierer', 1299, who: {_anna}), _l('Brot', 300), _l('Wein', 900, who: {_ben, _carl})]),
        participants: _people,
        paidBy: _anna,
      );
      expect(p.paidBy, _anna);
      expect(p.splitVersion, 1);
      expect(p.weights, {_anna: 1, _ben: 1, _carl: 1});
      expect(p.shares!.values.fold(0, (a, b) => a + b), p.totalCents);
      expect(p.shares![_anna], 1299 + 100);
      expect(p.shares![_ben], 100 + 450);
      expect(p.shares![_carl], 100 + 450);
      expect(p.shares![_lisa] ?? 0, 0);
    });

    test('Server-Form: for als Liste bei 2 von 3, Händler und Liter', () {
      final p = applySplit(
        _buy([
          PurchaseLine(title: 'Super E10', lineCents: 8153, quantity: 45.32, unit: LineUnit.l, unitPriceMills: 1799, category: 'tanken', forParticipants: const {_ben, _carl}),
        ]).copyWith(merchant: 'Aral'),
        participants: _people,
        paidBy: _ben,
      );
      final j = p.toServer();
      expect(j['merchant'], 'Aral');
      expect(j['household_id'], _hh);
      final item = (j['items'] as List).first as Map;
      expect(item['for'], [_ben, _carl]);
      expect(item['unit'], 'l');
      expect(item['unit_price_mills'], 1799);
      expect(p.lines.first.amountLabel, '45,32 l × 1,799 €/l');
    });
  });

  group('Konto gelöscht', () {
    test('gilt als ehemalig, steht hinten, Name bleibt', () {
      expect(_doraGone.isFormer, isTrue);
      expect(_doraGone.label, 'Dora (ehemaliges Mitglied)');
      expect(sortParticipants([_doraGone, _people[1], _people[0]]).map((p) => p.id), [_anna, _ben, _dora]);
    });

    test('neuer Bon wird ohne diese Person geteilt', () {
      final p = applySplit(_buy([_l('Brot', 900)]), participants: _withDora, paidBy: _anna);
      expect(p.weights, {_anna: 1, _ben: 1, _carl: 1});
      expect(p.shares, {_anna: 300, _ben: 300, _carl: 300});
      expect(p.toServer().toString(), isNot(contains(_dora)));
    });

    test('schon abgelehnter neuer Bon lässt sich ohne sie neu aufteilen', () {
      final stuck = _buy([_l('Brot', 900)], paidBy: _anna, shares: {_anna: 225, _ben: 225, _carl: 225, _dora: 225})
          .copyWith(weights: {_anna: 1, _ben: 1, _carl: 1, _dora: 1}, sync: SyncState.rejected);
      final p = applySplit(stuck, participants: _withDora, paidBy: _anna, weights: stuck.weights);
      expect(p.shares, {_anna: 300, _ben: 300, _carl: 300});
    });

    test('alter Beleg behält ihren Anteil, auch nach „Übernehmen“', () {
      final old = _oldWithDora();
      final p = applySplit(old, participants: _withDora, paidBy: old.paidBy!, weights: old.weights);
      expect(p.weights, old.weights);
      expect(p.shares, old.shares);
      // Ein alter Beleg aus der Zeit vor Dora bekommt sie nicht dazu
      final before = Purchase.fromJson({
        ..._buy([_l('Brot', 900)], id: 'davor', paidBy: _anna, shares: {_anna: 300, _ben: 300, _carl: 300}).toServer(),
        'weights': {_anna: 1, _ben: 1, _carl: 1},
        'created_by': 'u-anna',
      }, sync: SyncState.synced);
      expect(applySplit(before, participants: _withDora, paidBy: _anna, weights: before.weights).shares, before.shares);
    });

    testWidgets('Aufteilen-Seite: neuer Bon ohne sie, alter Beleg mit ihr', (tester) async {
      await tester.pumpWidget(MaterialApp(home: SplitScreen(key: const Key('neu'), purchase: _buy([_l('Brot', 900)]), participants: _withDora, paidBy: _anna)));
      expect(find.byKey(const Key('paid-by-$_dora')), findsNothing);
      expect(find.byKey(const Key('share-$_dora')), findsNothing);

      final old = _oldWithDora();
      final assigned = old.copyWith(lines: [_l('Einkauf', 4000, who: {_anna, _dora})]);
      await tester.pumpWidget(MaterialApp(home: SplitScreen(key: const Key('alt'), purchase: assigned, participants: _withDora, paidBy: _dora)));
      expect(tester.widget<ChoiceChip>(find.byKey(const Key('paid-by-$_dora'))).selected, isTrue);
      expect(find.text('Dora 20,00 €'), findsOneWidget);
      await tester.tap(find.byKey(const Key('split-line-0')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('line-who-$_dora')), findsOneWidget);
    });

    testWidgets('Saldo bleibt, Teilzahlung bleibt möglich', (tester) async {
      final c = ProviderContainer(overrides: [
        participantApiProvider.overrideWithValue(_FakeParticipants(_withDora)),
        settlementRemoteProvider.overrideWithValue(_FakeSettlements()),
      ]);
      addTearDown(c.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: GroupBalanceCard(householdId: _hh, purchases: [_oldWithDora()])))),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Dora (ehemaliges Mitglied)'), findsOneWidget);
      expect(find.text('bekommt 30,00 €'), findsOneWidget);
      expect(find.text('schuldet 10,00 €'), findsNWidgets(3));
      await tester.tap(find.byKey(const Key('settlement-add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settle-to')));
      await tester.pumpAndSettle();
      expect(find.text('Dora'), findsWidgets);
      expect(find.text('Lisa'), findsNothing);
    });
  });

  group('Auswertung', () {
    test('Tanken als eigene Gruppe, Händlername statt Kette', () {
      final fuel = Purchase(
        id: 'f',
        boughtOn: DateTime(2026, 12, 3),
        chain: 'other',
        merchant: 'Aral',
        totalCents: 8453,
        lines: [
          PurchaseLine(title: 'Super E10', lineCents: 8153, quantity: 45.32, unit: LineUnit.l, unitPriceMills: 1799, category: 'tanken'),
          const PurchaseLine(title: 'Kaffee', lineCents: 300, category: 'getraenke'),
        ],
        updatedAt: DateTime(2026, 12, 3),
      );
      expect(ExpenseStats.shopName(fuel), 'Aral');
      expect(ExpenseStats.byChain([fuel]).first.label, 'Aral');
      final cats = ExpenseStats.byCategory([fuel]);
      expect(cats.first.label, 'Tanken');
      expect(cats.first.cents, 8153);
      expect(cats.first.icon, '⛽');
    });
  });

  group('Abgleich', () {
    test('holt auch Gruppenbelege, Buch-Filter trennt sie', () async {
      final remote = FakeRemote()..uid = 'u-anna';
      remote.rows['g1'] = _buy([_l('Brot', 300)], id: 'g1', paidBy: _anna, shares: {_anna: 150, _ben: 150}).toServer();
      remote.rows['p1'] = Purchase(
        id: 'p1',
        boughtOn: DateTime(2026, 12, 21),
        chain: 'lidl',
        totalCents: 199,
        lines: [_l('Milch', 199)],
        updatedAt: DateTime(2026, 12, 21),
      ).toServer();
      final c = ProviderContainer(overrides: [expenseRemoteProvider.overrideWithValue(remote)]);
      addTearDown(c.dispose);
      c.read(expensesProvider);
      await c.read(expensesProvider.notifier).ready();
      await c.read(expensesProvider.notifier).sync();
      final s = c.read(expensesProvider);
      expect(s.inBook(null).map((p) => p.id), ['p1']);
      expect(s.inBook(_hh).map((p) => p.id), ['g1']);
    });
  });

  group('Aufteilen-Seite', () {
    testWidgets('Position nur für Ben, Anteile live, Ergebnis zurück', (tester) async {
      Purchase? result;
      final base = _buy([_l('Shampoo', 600), _l('Brot', 300), _l('PFAND', 25, kind: LineKind.pfand)]);
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  result = await Navigator.push<Purchase>(
                    context,
                    MaterialPageRoute(builder: (_) => SplitScreen(purchase: base, participants: _people, paidBy: _anna)),
                  );
                },
                child: const Text('los'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('los'));
      await tester.pumpAndSettle();
      // Ehemalige stehen nicht zur Wahl als Zahler
      expect(find.byKey(const Key('paid-by-$_lisa')), findsNothing);
      // Gleich auf 3: 925 → 309/308/308
      expect(find.byKey(const Key('share-$_anna')), findsOneWidget);

      await tester.tap(find.byKey(const Key('split-line-0')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('line-who-$_ben')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('line-done')));
      await tester.pumpAndSettle();
      // Shampoo 600 für Ben, Brot 300 + Pfand 25 (folgt Brot) für alle: 600 + 108,33
      expect(find.textContaining(RegExp(r'^Ben Müller 7,0[89] €$')), findsOneWidget);

      await tester.tap(find.byKey(const Key('paid-by-$_ben')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('split-done')));
      await tester.pumpAndSettle();
      expect(result, isNotNull);
      expect(result!.paidBy, _ben);
      expect(result!.lines.first.forParticipants, {_ben});
      expect(result!.shares!.values.fold(0, (a, b) => a + b), 925);
      expect(result!.shares![_ben], inInclusiveRange(708, 709));
    });

    testWidgets('Liter und Preis je Liter korrigieren', (tester) async {
      Purchase? result;
      final base = _buy([PurchaseLine(title: 'Super E10', lineCents: 8153, category: 'tanken')]);
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await Navigator.push<Purchase>(
              context,
              MaterialPageRoute(builder: (_) => SplitScreen(purchase: base, participants: _people, paidBy: _anna)),
            ),
            child: const Text('los'),
          ),
        ),
      ));
      await tester.tap(find.text('los'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('split-line-0')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('line-qty')), '45,32');
      await tester.tap(find.byKey(const Key('line-unit')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Liter').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('line-price')), '1,799');
      await tester.pump();
      await tester.tap(find.byKey(const Key('line-done')));
      await tester.pumpAndSettle();
      expect(find.text('45,32 l × 1,799 €/l'), findsOneWidget);
      await tester.tap(find.byKey(const Key('split-done')));
      await tester.pumpAndSettle();
      final l = result!.lines.first;
      expect(l.quantity, 45.32);
      expect(l.unit, LineUnit.l);
      expect(l.unitPriceMills, 1799);
      expect(l.lineCents, 8153, reason: 'Der Bonbetrag bleibt maßgeblich');
    });
  });

  group('Gruppen-Saldo', () {
    testWidgets('wer zahlt wem, als erledigt eintragen', (tester) async {
      final settlements = _FakeSettlements();
      final c = ProviderContainer(overrides: [
        participantApiProvider.overrideWithValue(_FakeParticipants()),
        settlementRemoteProvider.overrideWithValue(settlements),
      ]);
      addTearDown(c.dispose);
      // Anna zahlt 30 €, gleich auf drei → Ben und Carl schulden je 10 €
      final buys = [_buy([_l('Einkauf', 3000)], paidBy: _anna, shares: {_anna: 1000, _ben: 1000, _carl: 1000})];
      await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: GroupBalanceCard(householdId: _hh, purchases: buys)))),
      ));
      await tester.pumpAndSettle();
      expect(find.text('bekommt 20,00 €'), findsOneWidget);
      expect(find.text('schuldet 10,00 €'), findsNWidgets(2));
      expect(find.byKey(const Key('transfer-$_ben-$_anna')), findsOneWidget);

      await tester.tap(find.descendant(of: find.byKey(const Key('transfer-$_ben-$_anna')), matching: find.text('Erledigt')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Eintragen'));
      await tester.pumpAndSettle();
      expect(settlements.rows, hasLength(1));
      expect(settlements.rows.first['amount_cents'], 1000);
      expect(find.text('schuldet 10,00 €'), findsOneWidget);
      expect(find.text('Letzte Ausgleiche'), findsOneWidget);
    });

    test('Saldo mit Ausgleich ist null', () {
      final buys = [_buy([_l('Einkauf', 2000)], paidBy: _anna, shares: {_anna: 1000, _ben: 1000})];
      final s = Settlement(id: 's', householdId: _hh, fromParticipant: _ben, toParticipant: _anna, amountCents: 1000, settledOn: DateTime(2026, 12, 21));
      expect(SplitCalculator.balances(purchases: buys, settlements: [s]).values.every((v) => v == 0), isTrue);
    });
  });
}

