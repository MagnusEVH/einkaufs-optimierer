import 'package:einkaufs_optimierer/core/models/item_amount.dart';
import 'package:einkaufs_optimierer/core/services/list_paste.dart';
import 'package:einkaufs_optimierer/features/shopping_list/paste_list_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

List<String> names(String raw, {List<String> existing = const []}) =>
    ListPaste.parse(raw, existing: existing).map((e) => e.name).toList();

void main() {
  test('jede Zeile ein Artikel, Mengen werden erkannt', () {
    final r = ListPaste.parse('Milch\n2x Butter\n500 g Erdbeeren\nMehl 1,5 kg');
    expect(r.map((e) => e.name), ['Milch', 'Butter', 'Erdbeeren', 'Mehl']);
    expect(r[0].amount.isDefault, isTrue);
    expect(r[1].amount.quantity, 2);
    expect(r[2].amount.effectiveUnit, AmountUnit.g);
    expect(r[3].amount.quantity, 1.5);
    expect(r[2].text, '500 g Erdbeeren', reason: 'Text geht unverändert an addItem');
  });

  test('Aufzählungszeichen, Kästchen und Nummern fallen weg', () {
    expect(
      names('- Milch\n• Eier\n* Brot\n1. Käse\n2) Wurst\n[ ] Äpfel\n☐ Bananen\n- [x] Joghurt\n✓ Salz'),
      ['Milch', 'Eier', 'Brot', 'Käse', 'Wurst', 'Äpfel', 'Bananen', 'Joghurt', 'Salz'],
    );
  });

  test('Zahlen mit Punkt am Anfang sind Mengen, keine Nummern', () {
    final r = ListPaste.parse('2.5 kg Kartoffeln');
    expect(r.single.name, 'Kartoffeln');
    expect(r.single.amount.quantity, 2.5);
  });

  test('eine Zeile mit Kommas ist eine Aufzählung, Dezimalkomma bleibt', () {
    expect(names('Milch, Eier, Brot'), ['Milch', 'Eier', 'Brot']);
    expect(names('Mehl 1,5 kg'), ['Mehl']);
  });

  test('Leerzeilen, Überschriften, Rauschen und Dubletten fallen weg', () {
    expect(
      names('Einkaufsliste\n\nREWE:\nMilch\n  \n|\n---\n123\nmilch\nGurke.'),
      ['Milch', 'Gurke'],
    );
  });

  test('ganze Sätze sind keine Artikel', () {
    expect(names('Bitte denk daran, dass wir am Samstag zu Oma fahren und vorher noch tanken müssen'), isEmpty);
  });

  test('was schon auf der Liste steht, wird markiert', () {
    final r = ListPaste.parse('Milch\nEier', existing: ['milch', 'Brot']);
    expect(r[0].duplicate, isTrue);
    expect(r[1].duplicate, isFalse);
  });

  testWidgets('Blatt: Vorschau, Abwählen, Übernehmen', (tester) async {
    List<String>? result;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showPasteListSheet(context, existingNames: const ['Eier']),
            child: const Text('öffnen'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('öffnen'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '- Milch\n2x Butter\nEier');
    await tester.pump();
    expect(find.text('3 erkannt'), findsOneWidget);
    expect(find.text('steht schon auf der Liste'), findsOneWidget);
    // Eier ist vorab abgewählt → 2 Artikel
    expect(find.text('2 Artikel übernehmen'), findsOneWidget);

    await tester.tap(find.text('Butter'));
    await tester.pump();
    expect(find.text('1 Artikel übernehmen'), findsOneWidget);

    await tester.tap(find.text('1 Artikel übernehmen'));
    await tester.pumpAndSettle();
    expect(result, ['Milch']);
  });
}
