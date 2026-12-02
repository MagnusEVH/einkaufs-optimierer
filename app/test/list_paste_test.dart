import 'package:einkaufs_optimierer/core/models/item_amount.dart';
import 'package:einkaufs_optimierer/core/services/list_paste.dart';
import 'package:einkaufs_optimierer/features/shopping_list/paste_list_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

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

  Future<void> openSheet(WidgetTester tester, {PhotoTextReader? photoText, void Function(List<String>?)? onResult}) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              final r = await showPasteListSheet(context, existingNames: const ['Eier'], photoText: photoText);
              onResult?.call(r);
            },
            child: const Text('öffnen'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('öffnen'));
    await tester.pumpAndSettle();
  }

  testWidgets('Foto-Knopf fehlt ohne Texterkennung (nicht im Browser)', (tester) async {
    await openSheet(tester);
    expect(find.byKey(const Key('zettel-foto')), findsNothing);
    expect(find.textContaining('Text-Symbol'), findsOneWidget, reason: 'Live-Text-Hinweis bleibt');
  });

  testWidgets('Zettel-Foto: erkannter Text landet in der Vorschau', (tester) async {
    ImageSource? asked;
    List<String>? result;
    await openSheet(
      tester,
      photoText: (source) async {
        asked = source;
        return 'Einkaufsliste\nMilch\n2x Butter\nEier';
      },
      onResult: (r) => result = r,
    );
    await tester.tap(find.byKey(const Key('zettel-foto')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zettel fotografieren'));
    await tester.pumpAndSettle();

    expect(asked, ImageSource.camera);
    expect(find.text('3 erkannt'), findsOneWidget, reason: 'Überschrift fällt weg');
    expect(find.text('2 Artikel übernehmen'), findsOneWidget, reason: 'Eier steht schon auf der Liste');
    await tester.tap(find.text('2 Artikel übernehmen'));
    await tester.pumpAndSettle();
    expect(result, ['Milch', '2x Butter']);
  });

  testWidgets('Zettel-Foto: Fotos-Auswahl, Text wird angehängt', (tester) async {
    ImageSource? asked;
    await openSheet(tester, photoText: (source) async {
      asked = source;
      return 'Brot';
    });
    await tester.enterText(find.byType(TextField), 'Milch');
    await tester.pump();
    await tester.tap(find.byKey(const Key('zettel-foto')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Foto auswählen'));
    await tester.pumpAndSettle();
    expect(asked, ImageSource.gallery);
    expect(find.text('2 erkannt'), findsOneWidget);
  });

  testWidgets('Zettel-Foto: nichts lesbar → Hinweis auf Live Text', (tester) async {
    await openSheet(tester, photoText: (_) async => '');
    await tester.tap(find.byKey(const Key('zettel-foto')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zettel fotografieren'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Nichts erkannt'), findsOneWidget);
  });

  testWidgets('Zettel-Foto: Fehler (kein Internet) wird gemeldet', (tester) async {
    await openSheet(tester, photoText: (_) async => throw Exception('Texterkennung konnte nicht geladen werden (Internet nötig)'));
    await tester.tap(find.byKey(const Key('zettel-foto')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zettel fotografieren'));
    await tester.pumpAndSettle();
    expect(find.text('Texterkennung konnte nicht geladen werden (Internet nötig)'), findsOneWidget);
  });

  testWidgets('Zettel-Foto: abgebrochen → nichts passiert', (tester) async {
    await openSheet(tester, photoText: (_) async => null);
    await tester.tap(find.byKey(const Key('zettel-foto')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zettel fotografieren'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byType(CheckboxListTile), findsNothing);
  });
}
