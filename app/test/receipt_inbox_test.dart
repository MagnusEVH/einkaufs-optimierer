// Bon-Postfach: Weiterleitungs-Adresse, offene eBons, Einlesen über bon.html.

import 'package:einkaufs_optimierer/core/services/receipt_inbox_service.dart';
import 'package:einkaufs_optimierer/features/wallet/receipt_inbox_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeInboxApi extends ReceiptInboxApi {
  final bool on;
  String codeValue = '0a1b2c3d4e5f';
  List<InboxReceipt> list;
  String? pdf = 'JVBERi0xLjQ=';
  final calls = <String>[];
  FakeInboxApi({this.on = true, List<InboxReceipt>? list})
      : list = list ?? [InboxReceipt(id: 'r1', receivedAt: DateTime(2026, 12, 18, 9, 5), subject: 'Dein REWE eBon')];

  @override
  String get baseAddress => 'postfach@example.org';
  @override
  bool get available => on;
  @override
  Future<String?> code({bool renew = false}) async {
    calls.add('code renew=$renew');
    if (renew) codeValue = 'ffffffffffff';
    return codeValue;
  }

  @override
  Future<List<InboxReceipt>> pending() async => list;
  @override
  Future<String?> take(String id) async {
    calls.add('take $id');
    return pdf;
  }
}

Future<({List<String> stashed, List<int> opened})> pump(WidgetTester t, FakeInboxApi api, {bool stashOk = true}) async {
  final stashed = <String>[];
  final opened = <int>[];
  await t.pumpWidget(MaterialApp(
    home: Scaffold(
      body: ReceiptInboxCard(
        api: api,
        stash: (b) {
          stashed.add(b);
          return stashOk;
        },
        openBonPage: () => opened.add(1),
      ),
    ),
  ));
  await t.pumpAndSettle();
  return (stashed: stashed, opened: opened);
}

void main() {
  test('forwardAddress: Plus-Adresse, Unsinn abgelehnt', () {
    expect(forwardAddress('postfach@gmail.com', '0a1b2c3d4e5f'), 'postfach+0a1b2c3d4e5f@gmail.com');
    expect(forwardAddress(' postfach+alt@gmail.com ', '0a1b2c3d4e5f'), 'postfach+0a1b2c3d4e5f@gmail.com');
    expect(forwardAddress('', '0a1b2c3d4e5f'), isNull);
    expect(forwardAddress('a@b@c', '0a1b2c3d4e5f'), isNull);
    expect(forwardAddress('postfach@gmail.com', 'ABC'), isNull);
  });

  test('InboxReceipt.fromJson', () {
    expect(InboxReceipt.fromJson({'id': 1}), isNull);
    final r = InboxReceipt.fromJson({'id': 'x', 'received_at': '2026-12-18T08:00:00Z', 'filename': 'a.pdf'})!;
    expect(r.title, 'a.pdf');
  });

  testWidgets('ohne Konto/Adresse: nichts zu sehen', (t) async {
    await pump(t, FakeInboxApi(on: false));
    expect(find.byKey(const Key('receipt_inbox_card')), findsNothing);
  });

  testWidgets('zeigt Adresse und offene eBons; Einlesen übergibt PDF und öffnet bon.html', (t) async {
    final api = FakeInboxApi();
    final r = await pump(t, api);
    expect(find.text('postfach+0a1b2c3d4e5f@example.org'), findsOneWidget);
    expect(find.text('Dein REWE eBon'), findsOneWidget);
    await t.tap(find.text('Einlesen'));
    await t.pumpAndSettle();
    expect(api.calls, contains('take r1'));
    expect(r.stashed, ['JVBERi0xLjQ=']);
    expect(r.opened, [1]);
    expect(find.text('Dein REWE eBon'), findsNothing, reason: 'aus der Liste');
  });

  testWidgets('Laden scheitert: Hinweis, nichts geöffnet', (t) async {
    final api = FakeInboxApi()..pdf = null;
    final r = await pump(t, api);
    await t.tap(find.text('Einlesen'));
    await t.pumpAndSettle();
    expect(find.textContaining('ließ sich nicht laden'), findsOneWidget);
    expect(r.opened, isEmpty);
  });

  testWidgets('neue Adresse nur nach Rückfrage', (t) async {
    final api = FakeInboxApi(list: const []);
    await pump(t, api);
    expect(find.text('Gerade keine eBons im Postfach.'), findsOneWidget);
    await t.tap(find.text('Neue Adresse erzeugen'));
    await t.pumpAndSettle();
    await t.tap(find.text('Abbrechen'));
    await t.pumpAndSettle();
    expect(api.calls.where((c) => c == 'code renew=true'), isEmpty);
    await t.tap(find.text('Neue Adresse erzeugen'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(TextButton, 'Neue Adresse'));
    await t.pumpAndSettle();
    expect(find.text('postfach+ffffffffffff@example.org'), findsOneWidget);
  });
}
