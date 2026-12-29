// Artikel-Kachel: Name und Menge bleiben in der Karte, auch auf schmalen Handys.

import 'package:einkaufs_optimierer/core/models/item_amount.dart';
import 'package:einkaufs_optimierer/core/widgets/item_tile.dart';
import 'package:einkaufs_optimierer/features/shopping_list/item_label.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget tile, {double scale = 1}) => tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: Material(child: Center(
            // Wie in der App: gleich hohe Körbe in einer Reihe
            child: IntrinsicHeight(child: Row(mainAxisSize: MainAxisSize.min, children: [tile])),
          )),
        ),
      ));

  testWidgets('schmale Kachel: Name unter dem Bild, darunter die ganze Menge', (tester) async {
    for (final scale in [1.0, 1.3]) {
      await pump(
        tester,
        ItemTile(icon: 'bild:eier', name: 'Eier', amount: '999 Packungen', width: 88, onTap: () {}),
        scale: scale,
      );
      expect(tester.takeException(), isNull);
      final card = tester.getRect(find.byType(ItemTile));
      final name = tester.getRect(find.text('Eier'));
      final amount = tester.getRect(find.text('999 Packungen'));
      expect(name.top, greaterThan(tester.getRect(find.byType(ItemIcon)).top));
      expect(amount.top, greaterThanOrEqualTo(name.bottom));
      expect(amount.left, greaterThanOrEqualTo(card.left));
      expect(amount.right, lessThanOrEqualTo(card.right));
      expect(amount.bottom, lessThanOrEqualTo(card.bottom));
    }
  });

  testWidgets('langer Name: höchstens zwei Zeilen, Größe und Menge bleiben sichtbar', (tester) async {
    await pump(
      tester,
      ItemTile(
        icon: 'bild:bratwurst',
        name: 'Rügenwalder Mühle Vegane Mühlen Bratwurst',
        size: '180 g',
        amount: '2×',
        width: 110,
        onTap: () {},
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.widget<Text>(find.textContaining('Rügenwalder')).maxLines, 2);
    expect(find.text('180 g'), findsOneWidget);
    expect(find.text('2×'), findsOneWidget);
  });

  testWidgets('Vorlesen: Name, Menge, prüfen, erledigt', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(
      tester,
      ItemTile(icon: 'bild:x', name: 'Milch', amount: '500 ml', needsCheck: true, done: true, width: 110, onTap: () {}),
    );
    expect(find.bySemanticsLabel('Milch, 500 ml, bitte prüfen, erledigt'), findsOneWidget);
    semantics.dispose();
  });

  group('Beschriftung', () {
    ItemLabel of(String raw, [ItemAmount a = ItemAmount.none]) => ItemLabel.parse(raw, a);

    test('Grundartikel nur, wenn der Name ihn nicht nennt', () {
      expect(of('Schokolade · Milka Alpenmilch').kind, 'Schokolade');
      expect(of('Schokolade · Milka Alpenmilch').name, 'Milka Alpenmilch');
      expect(of('Spaghetti · Barilla Spaghetti').kind, '');
      expect(of('Milch').kind, '');
    });

    test('Packungsgröße und Menge getrennt', () {
      final l = of('Waschmittel · Ariel Voll Pulver 5,2 kg', const ItemAmount(2, AmountUnit.stk));
      expect((l.name, l.kind, l.size, l.amount), ('Ariel Voll Pulver', 'Waschmittel', '5,2 kg', '2×'));
      expect(of('Milch', const ItemAmount(500, AmountUnit.ml)).amount, '500 ml');
      expect(of('Mineralwasser 6 ×', const ItemAmount(1.5, AmountUnit.l)).amount, '6 × 1,5 l');
      expect(of('Milch 1,5 %').name, 'Milch 1,5 %');
    });
  });
}
