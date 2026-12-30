// Zahlen aus Eingabefeldern: „1.200“ sind tausendzweihundert, nicht 1,2.

import 'package:einkaufs_optimierer/core/models/item_amount.dart';
import 'package:einkaufs_optimierer/core/models/purchase.dart';
import 'package:einkaufs_optimierer/core/services/german_number.dart';
import 'package:einkaufs_optimierer/core/services/participant_service.dart';
import 'package:einkaufs_optimierer/core/services/settlement_service.dart';
import 'package:einkaufs_optimierer/core/services/wallet_service.dart';
import 'package:einkaufs_optimierer/features/expenses/group_balance.dart';
import 'package:einkaufs_optimierer/features/expenses/split_screen.dart';
import 'package:einkaufs_optimierer/features/stores_map/widgets/report_sheet.dart';
import 'package:einkaufs_optimierer/features/wallet/wallet_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _hh = 'hh-1', _anna = 'p-anna', _ben = 'p-ben';
const _people = [
  Participant(id: _anna, householdId: _hh, name: 'Anna', userId: 'u-anna', isMe: true),
  Participant(id: _ben, householdId: _hh, name: 'Ben', userId: 'u-ben'),
];

class _Parts implements ParticipantApi {
  @override
  String? get userId => 'u-anna';
  @override
  Future<List<Map<String, dynamic>>> fetch(String householdId) async => [
        for (final p in _people) {'id': p.id, 'household_id': _hh, 'user_id': p.userId, 'display_name': p.name}
      ];
}

class _Settlements implements SettlementRemote {
  final saved = <Map<String, dynamic>>[];
  @override
  String? get userId => 'u-anna';
  @override
  Future<List<Map<String, dynamic>>> fetch(String householdId) async => saved;
  @override
  Future<Map<String, dynamic>> save(Map<String, dynamic> s) async {
    saved.add(s);
    return s;
  }

  @override
  Future<void> delete(String id) async {}
}

Purchase _buy(PurchaseLine line) => Purchase(
      id: 'b1',
      householdId: _hh,
      paidBy: _anna,
      boughtOn: DateTime(2026, 12, 10),
      chain: 'rewe',
      totalCents: line.lineCents,
      lines: [line],
      shares: {_anna: line.lineCents ~/ 2, _ben: line.lineCents - line.lineCents ~/ 2},
      updatedAt: DateTime(2026, 12, 10),
    );

/// Trägt einen Ausgleich mit [text] ein. null = Speichern ist gesperrt.
Future<int?> _settle(WidgetTester tester, String text) async {
  SharedPreferences.setMockInitialValues({});
  final remote = _Settlements();
  final c = ProviderContainer(overrides: [
    participantApiProvider.overrideWithValue(_Parts()),
    settlementRemoteProvider.overrideWithValue(remote),
  ]);
  addTearDown(c.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: c,
    child: MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: GroupBalanceCard(householdId: _hh, purchases: [_buy(PurchaseLine(title: 'Miete', lineCents: 300000))]),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('settlement-add')));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('settle-amount')), text);
  await tester.pump();
  final save = find.byKey(const Key('settle-save'));
  if (tester.widget<FilledButton>(save).onPressed == null) return null;
  await tester.tap(save);
  await tester.pumpAndSettle();
  return remote.saved.single['amount_cents'] as int;
}

/// Trägt bei einer Position Menge, Einheit und Preis ein.
Future<PurchaseLine> _split(WidgetTester tester, {required String qty, String? unit, String price = ''}) async {
  Purchase? result;
  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => TextButton(
        onPressed: () async => result = await Navigator.push<Purchase>(
          context,
          MaterialPageRoute(
            builder: (_) => SplitScreen(purchase: _buy(PurchaseLine(title: 'Artikel', lineCents: 2400)), participants: _people, paidBy: _anna),
          ),
        ),
        child: const Text('los'),
      ),
    ),
  ));
  await tester.tap(find.text('los'));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('split-line-0')));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('line-qty')), qty);
  if (unit != null) {
    await tester.ensureVisible(find.byKey(const Key('line-unit')));
    await tester.tap(find.byKey(const Key('line-unit')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(unit).last);
    await tester.pumpAndSettle();
  }
  await tester.enterText(find.byKey(const Key('line-price')), price);
  await tester.pump();
  await tester.ensureVisible(find.byKey(const Key('line-done')));
  await tester.tap(find.byKey(const Key('line-done')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('split-done')));
  await tester.pumpAndSettle();
  return result!.lines.single;
}

void main() {
  test('parseGermanNumber', () {
    const money = {
      '1.200': 1200.0, '1.234.567': 1234567.0, '1.200,50': 1200.5, '1.200,': 1200.0, '12,505': 12.505, //
      '12.5': 12.5, '12.50': 12.5, '12,50': 12.5, '0.500': 0.5, ',5': 0.5, '.5': 0.5, '12.': 12.0, '12,': 12.0, ' 7 ': 7.0, //
      '': null, '.': null, ',': null, '1.2.3': null, '1,200.50': null, '1200.500': null, '12.00,50': null, '-5': null, 'abc': null, '1e3': null, //
    };
    for (final e in money.entries) {
      expect(parseGermanNumber(e.key), e.value, reason: '„${e.key}“');
    }
    const fine = {'1.799': 1.799, '1,799': 1.799, '1.200,50': 1200.5, '1200.500': 1200.5, '45.32': 45.32, '1.200.000': null};
    for (final e in fine.entries) {
      expect(parseGermanNumber(e.key, threeDecimals: true), e.value, reason: '„${e.key}“ mit drei Nachkommastellen');
    }
  });

  group('Ausgleich erfassen', () {
    const cases = {
      '1.200': 120000,
      '12.000': 1200000,
      '1.200,50': 120050,
      '1200,50': 120050,
      '1200': 120000,
      '12.5': 1250,
      '12.50': 1250,
      '12,50': 1250,
      '0.500': 50,
      '1,200.50': null, // englisch geschrieben: lieber sperren als 1,20 € speichern
      '12.50,5': null,
      '1.2.3': null,
      '200.000': null, // über der Grenze von 100.000 €
      '0': null,
    };
    for (final e in cases.entries) {
      testWidgets('„${e.key}“ → ${e.value ?? 'gesperrt'}', (tester) async {
        expect(await _settle(tester, e.key), e.value);
      });
    }
  });

  group('Menge und Preis beim Aufteilen', () {
    testWidgets('„1.200“ g sind 1200 g', (tester) async {
      expect((await _split(tester, qty: '1.200', unit: 'g')).quantity, 1200);
    });
    testWidgets('„1.200“ Stück sind 1200 Stück', (tester) async {
      expect((await _split(tester, qty: '1.200')).quantity, 1200);
    });
    testWidgets('kg und Liter haben drei Nachkommastellen: „1.234“ kg bleibt 1,234 kg', (tester) async {
      expect((await _split(tester, qty: '1.234', unit: 'kg')).quantity, 1.234);
    });
    testWidgets('Spritpreis „1.799“ bleibt 1,799 € je Liter', (tester) async {
      final l = await _split(tester, qty: '45.32', unit: 'Liter', price: '1.799');
      expect(l.quantity, 45.32);
      expect(l.unitPriceMills, 1799);
    });
  });

  test('Preis melden: „1.200“ wird nicht zu 1,20 €', () {
    expect(parsePriceCents('1.200'), -1, reason: 'über 1.000 €, die App fragt nach');
    expect(parsePriceCents('1.000'), 100000);
    expect(parsePriceCents('3.49'), 349);
    expect(parsePriceCents('999,99 €'), 99999);
  });

  test('Liste: „1.500 g“ sind 1,5 kg, „1.500 l“ bleibt 1,5 l', () {
    expect(parseItemInput('1.500 g Mehl').amount, const ItemAmount(1.5, AmountUnit.kg));
    expect(parseItemInput('Milch 1.500 ml').amount, const ItemAmount(1.5, AmountUnit.l));
    expect(parseItemInput('6 x 1.500 ml Wasser').name, 'Wasser 1500 ml');
    expect(parseItemInput('1.500 l Milch').amount, const ItemAmount(1.5, AmountUnit.l));
    expect(parseItemInput('1.250 kg Kartoffeln').amount, const ItemAmount(1.25, AmountUnit.kg));
    expect(parseItemInput('1.5 kg Mehl').amount, const ItemAmount(1.5, AmountUnit.kg));
    expect(parseItemInput('0.500 kg Hack').amount, const ItemAmount(500, AmountUnit.g));
  });

  testWidgets('Coupon: Komma und Tausenderpunkt im Mindesteinkaufswert', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: WalletScreen())));
    await tester.pumpAndSettle();
    for (final (text, cents) in [('12,50', 1250), ('1.200', 120000), ('12.5', 1250), ('', 0)]) {
      await tester.tap(find.byTooltip('Coupon hinzufügen'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Coupon-Titel (z. B. 15% auf Molkereiprodukte)'), 'Probe "$text"');
      await tester.enterText(find.widgetWithText(TextField, 'Rabatt in %'), '12,5');
      await tester.enterText(find.widgetWithText(TextField, 'Mindesteinkaufswert in Euro (optional, 0 = kein)'), text);
      await tester.tap(find.text('Coupon speichern'));
      await tester.pumpAndSettle();
      final c = WalletService.coupons.firstWhere((c) => c.title == 'Probe "$text"');
      expect(c.minSpendCents, cents, reason: text);
      expect(c.discountValue, 12.5);
    }
  });
}
