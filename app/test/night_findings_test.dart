// Fehler aus den Durchsichten der Nachtschicht (27. bis 29.12.2026): gemeinsame
// Liste bei langsamem Netz, Mengen, Marken, Preise, Ausgaben, Coupon.

import 'dart:async';

import 'package:einkaufs_optimierer/core/models/item_amount.dart';
import 'package:einkaufs_optimierer/core/models/loyalty_wallet.dart';
import 'package:einkaufs_optimierer/core/models/price_info.dart';
import 'package:einkaufs_optimierer/core/models/purchase.dart';
import 'package:einkaufs_optimierer/core/models/store.dart';
import 'package:einkaufs_optimierer/core/services/catalog_service.dart';
import 'package:einkaufs_optimierer/core/services/community_price_service.dart';
import 'package:einkaufs_optimierer/core/services/expense_rights.dart';
import 'package:einkaufs_optimierer/core/services/grundartikel.dart';
import 'package:einkaufs_optimierer/core/services/household_service.dart';
import 'package:einkaufs_optimierer/core/services/item_icons.dart';
import 'package:einkaufs_optimierer/core/services/known_price_service.dart';
import 'package:einkaufs_optimierer/core/services/list_sync.dart';
import 'package:einkaufs_optimierer/core/services/optimizer_service.dart';
import 'package:einkaufs_optimierer/core/services/participant_service.dart';
import 'package:einkaufs_optimierer/core/services/preferences_storage.dart';
import 'package:einkaufs_optimierer/core/services/price_match.dart';
import 'package:einkaufs_optimierer/core/services/split_calculator.dart';
import 'package:einkaufs_optimierer/core/services/wallet_service.dart';
import 'package:einkaufs_optimierer/core/theme/app_theme.dart';
import 'package:einkaufs_optimierer/features/expenses/split_screen.dart';
import 'package:einkaufs_optimierer/features/shopping_list/amount_editor.dart';
import 'package:einkaufs_optimierer/features/shopping_list/shopping_list_controller.dart';
import 'package:einkaufs_optimierer/features/shopping_list/shopping_list_screen.dart';
import 'package:einkaufs_optimierer/features/wallet/wallet_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'list_sync_test.dart' show Device, FakeServer, row;

/// Langsames Netz: Anlegen und Laden warten, bis der Test sie freigibt.
class _Slow extends Device {
  Completer<void>? insertGate, fetchGate;
  bool loseAnswer = false;
  _Slow(super.server);

  @override
  Future<void> insert(Map<String, dynamic> row) async {
    await insertGate?.future;
    await super.insert(row);
    if (loseAnswer) {
      loseAnswer = false;
      throw const SyncFailure(SyncProblem.offline, 'Antwort verloren');
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetchSince(String h, DateTime? since) async {
    final rows = await super.fetchSince(h, since);
    final gate = fetchGate;
    fetchGate = null;
    await gate?.future;
    return rows;
  }
}

Future<void> _tick() => Future<void>.delayed(const Duration(milliseconds: 20));

PurchaseLine _l(String t, int c, {String kind = LineKind.artikel, Set<String> who = const {}}) =>
    PurchaseLine(title: t, lineCents: c, kind: kind, forParticipants: who);

Purchase _old(Map<String, num> weights, Map<String, int> shares) => Purchase(
      id: 'alt',
      householdId: 'h',
      paidBy: 'anna',
      boughtOn: DateTime(2026, 12, 1),
      chain: 'rewe',
      totalCents: 3000,
      lines: [_l('Einkauf', 3000)],
      weights: weights,
      shares: shares,
      createdBy: 'u-anna',
      sync: SyncState.synced,
      updatedAt: DateTime(2026, 12, 1),
    );

Participant _p(String id, {DateTime? left}) =>
    Participant(id: id, householdId: 'h', name: id, userId: 'u-$id', leftAt: left, isMe: id == 'anna');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(CatalogService.loadCatalog);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PreferencesStorage.simulateReload();
    CatalogService.clearUsage();
  });

  group('Gemeinsame Liste, langsames Netz', () {
    late FakeServer server;
    late _Slow dev;
    late ListSync a;
    setUp(() async {
      server = FakeServer();
      dev = _Slow(server);
      a = ListSync(dev, 'h1');
      await a.open(listen: false);
    });

    test('Menge ändern, während das Anlegen unterwegs ist, kommt an', () async {
      final gate = dev.insertGate = Completer();
      final adding = a.add(row('1', 'Hackfleisch'));
      await _tick();
      await a.patch('1', {'quantity': 500, 'unit': 'g'});
      gate.complete();
      await adding;
      await a.sync();
      expect(server.rows['1']!['quantity'], 500);
      expect(a.rows.single.quantity, 500);
    });

    test('Löschen, während das Anlegen unterwegs ist, bleibt gelöscht', () async {
      final gate = dev.insertGate = Completer();
      final adding = a.add(row('1', 'Milch'));
      await _tick();
      await a.delete('1');
      gate.complete();
      await adding;
      await a.sync();
      expect(server.rows['1']!['deleted_at'], isNotNull);
      expect(a.rows, isEmpty);
    });

    test('Anlegen kam an, Antwort ging verloren: spätere Änderung kommt trotzdem an', () async {
      dev.loseAnswer = true;
      await a.add(row('1', 'Käse'));
      await a.patch('1', {'quantity': 3});
      await a.sync();
      expect(server.rows['1']!['quantity'], 3);
      expect(a.pendingCount, 0);
    });

    test('Gelöschtes taucht durch eine ältere Antwort nicht wieder auf', () async {
      await a.add(row('1', 'Butter'));
      final gate = dev.fetchGate = Completer();
      final pulling = a.pull();
      await _tick();
      await a.delete('1');
      final seen = <int>[];
      a.onChanged = () => seen.add(a.rows.length);
      gate.complete();
      await pulling;
      expect(seen, everyElement(0));
      expect(a.rows, isEmpty);
    });
  });

  group('Marken', () {
    test('Der genannte Artikel zählt, die Sorte nicht', () {
      expect(ItemIcons.iconFor('Barilla Lasagne'), isNot('bild:spaghetti'));
      expect(ItemIcons.iconFor('Barilla'), 'bild:spaghetti');
      expect(ItemIcons.categoryFor('Ricola Tee').id, Warengruppe.getraenke);
      expect(ItemIcons.iconFor('Ricola Zitrone'), 'bild:bonbons');
    });
    test('Bekannte Marken landen nicht in Sonstiges', () {
      expect(ItemIcons.categoryFor('Rama').id, Warengruppe.molkerei);
      expect(ItemIcons.categoryFor('Lätta').id, Warengruppe.molkerei);
      expect(ItemIcons.categoryFor('Exquisa').id, Warengruppe.molkerei);
      expect(ItemIcons.categoryFor('Capri Sun').id, Warengruppe.getraenke);
      expect(ItemIcons.categoryFor('Granini').id, Warengruppe.getraenke);
      expect(ItemIcons.categoryFor('Mirácoli').id, Warengruppe.vorrat);
    });
  });

  group('Preise', () {
    test('Neuere Händlermeldung schlägt älteren Gemeinschaftspreis', () {
      final butter = CatalogService.products.firstWhere((p) => p.name == 'Deutsche Markenbutter 250g');
      const netto = SupermarketChain.netto;
      addTearDown(() {
        CommunityPriceService.setForTest({});
        KnownPriceService.setForTest(const []);
      });
      KnownPriceService.setForTest([KnownPrice(butter.id, netto, 99, DateTime(2026, 12, 16), 'https://www.presseportal.de/pm/1')]);
      CommunityPriceService.setForTest({'${butter.id}|netto': CommunityPrice(115, 2, DateTime(2026, 12, 10))});
      final now = DateTime(2026, 12, 20);
      expect(OptimizerService.unitPrice(butter, netto, now), 99);
      CommunityPriceService.setForTest({'${butter.id}|netto': CommunityPrice(115, 2, DateTime(2026, 12, 18))});
      expect(OptimizerService.priceOf(butter, netto, now)!.origin, PriceOrigin.community);
    });

    test('Light-Gouda und alkoholfreies Pils sind etwas anderes', () {
      expect(matchProduct(name: 'Gouda jung 30% Fett', brand: 'Milbona', quantity: '400 g'), isNull);
      expect(matchProduct(name: 'Gouda jung 48% Fett i. Tr.', brand: 'Milbona', quantity: '400 g')?.name, 'Gouda jung in Scheiben 400g');
      expect(matchProduct(name: 'Krombacher Pils 0,0%', brand: 'Krombacher', quantity: '0,5 l'), isNull);
      expect(matchProduct(name: 'Krombacher Pils 4,8%', brand: 'Krombacher', quantity: '0,5 l')?.name, 'Krombacher Pils 0,5L Flasche');
    });
  });

  group('Ausgaben', () {
    test('Leergut geht an alle, Pfand folgt dem Artikel', () {
      final r = SplitCalculator.computeShares(
        lines: [_l('Nudeln', 200), _l('Shampoo', 300, who: {'ben'}), _l('Leergut', -500, kind: LineKind.leergut)],
        totalCents: 0,
        participants: ['anna', 'ben'],
        tieBreakSeed: 'x',
      );
      expect(r, {'anna': -150, 'ben': 150});
    });

    test('Alter Beleg: Ausgetretene bleiben dabei, neue Mitglieder starten mit 0', () {
      final old = _old({'anna': 1, 'ben': 1, 'lisa': 1}, {'anna': 1000, 'ben': 1000, 'lisa': 1000});
      final people = [_p('anna'), _p('ben'), _p('neu'), _p('lisa', left: DateTime(2026, 12, 10))];
      final p = applySplit(old, participants: people, paidBy: 'anna', weights: old.weights);
      expect(p.shares!..removeWhere((_, v) => v == 0), old.shares);
    });

    testWidgets('Aufteilen-Seite: „Übernehmen“ ohne Änderung verschiebt nichts', (tester) async {
      final old = _old({'anna': 1, 'ben': 1, 'lisa': 1}, {'anna': 1000, 'ben': 1000, 'lisa': 1000});
      final people = [_p('anna'), _p('ben'), _p('neu'), _p('lisa', left: DateTime(2026, 12, 10))];
      Purchase? result;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () async => result = await Navigator.push<Purchase>(
                c, MaterialPageRoute(builder: (_) => SplitScreen(purchase: old, participants: people, paidBy: 'anna'))),
            child: const Text('auf'),
          ),
        ),
      ));
      await tester.tap(find.text('auf'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('split-done')));
      await tester.pumpAndSettle();
      expect(result!.shares!['lisa'], 1000);
      expect(result!.shares!['neu'] ?? 0, 0);
    });

    test('Eigener, noch nicht gesendeter Bon lässt sich ändern, fremde nicht', () {
      const h = Household(id: 'h', name: 'WG', myRole: HouseholdRole.member, expenseMode: ExpenseMode.admins);
      final base = _old({'anna': 1}, {'anna': 3000});
      final mine = Purchase.fromJson({...base.toJson(), 'created_by': null}, sync: SyncState.pending);
      final theirs = Purchase.fromJson({...base.toJson(), 'created_by': null}, sync: SyncState.synced);
      expect(ExpenseRights.canEditPurchase(h, mine, 'u-ben'), isTrue);
      expect(ExpenseRights.canEditPurchase(h, theirs, 'u-ben'), isFalse);
      expect(ExpenseRights.canEditPurchase(h, base, 'u-ben'), isFalse);
    });
  });

  group('Oberfläche', () {
    testWidgets('„Packung“ bleibt bei 320 Punkt und 200 % Schrift ganz', (tester) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        home: MediaQuery(
          data: const MediaQueryData(size: Size(320, 700), textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: AmountEditor(amount: ItemAmount.none, suggested: AmountUnit.stk, onChanged: (_) {}),
            ),
          ),
        ),
      ));
      tester.takeException(); // andere Zeilen sind hier nicht gefragt
      final p = tester.renderObject<RenderParagraph>(find.descendant(of: find.text('Packung'), matching: find.byType(RichText)));
      expect(p.getMaxIntrinsicWidth(double.infinity), lessThanOrEqualTo(p.size.width + 0.5));
    });

    Future<ProviderContainer> openList(WidgetTester tester, Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(theme: buildAppTheme(), home: const Scaffold(body: ShoppingListScreen())),
      ));
      await tester.pumpAndSettle();
      c.read(shoppingListProvider.notifier).clearList();
      await tester.pumpAndSettle();
      return c;
    }

    testWidgets('„Wie gewohnt“ erkennt Artikel mit Größe', (tester) async {
      final c = await openList(tester, const Size(900, 1400));
      c.read(shoppingListProvider.notifier).addItem('2 x 250 g Butter');
      await tester.pumpAndSettle();
      expect(c.read(shoppingListProvider).items.single.rawText, 'Butter 250 g');
      await tester.tap(find.byKey(const Key('usual_Butter')), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(c.read(shoppingListProvider).items, hasLength(1));
    });

    testWidgets('Neuer Artikel fällt beim Zurückscrollen nicht noch einmal', (tester) async {
      final c = await openList(tester, const Size(390, 600));
      final ctrl = c.read(shoppingListProvider.notifier);
      for (final t in ['Brot', 'Kaffee', 'Toilettenpapier', 'Katzenfutter', 'Windeln', 'Pizza', 'Chips', 'Hackfleisch', 'Reis', 'Milch',
        'Shampoo', 'Hundefutter', 'Cola', 'Lachs', 'Nudeln', 'Honig', 'Senf', 'Käse', 'Kekse', 'Eis', 'Bier', 'Zahnpasta', 'Salz', 'Zimt']) {
        ctrl.addItem(t);
      }
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Äpfel');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      final list = find.byType(CustomScrollView);
      // Nur, was gerade wirklich halb durchsichtig ist (fallendes Bild)
      bool falling() => tester
          .widgetList<Opacity>(find.descendant(of: list, matching: find.byType(Opacity)))
          .any((o) => o.opacity > 0 && o.opacity < 1);
      await tester.drag(list, const Offset(0, -3000));
      await tester.pumpAndSettle();
      final scroll = tester.state<ScrollableState>(find.descendant(of: list, matching: find.byType(Scrollable)).first);
      expect(find.text('Äpfel'), findsNothing, reason: 'Liste muss lang genug sein');
      scroll.position.jumpTo(0);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(falling(), isFalse);
      await tester.pumpAndSettle();
    });

    testWidgets('Coupon: Betrag in Euro, Unlesbares wird nicht still zu 10', (tester) async {
      tester.view.physicalSize = const Size(1200, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: WalletScreen())));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Coupon hinzufügen'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Coupon-Titel (z. B. 15% auf Molkereiprodukte)'), 'Euro-Probe');
      await tester.enterText(find.widgetWithText(TextField, 'Rabatt in %'), 'abc');
      await tester.tap(find.text('Coupon speichern'));
      await tester.pumpAndSettle();
      Iterable<UserCoupon> saved() => WalletService.coupons.where((c) => c.title == 'Euro-Probe');
      expect(saved(), isEmpty);
      await tester.tap(find.text('Prozent (%)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Betrag (€)').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Rabatt in €'), '2,50');
      await tester.tap(find.text('Coupon speichern'));
      await tester.pumpAndSettle();
      expect(saved().single.discountValue, 250);
    });
  });
}
