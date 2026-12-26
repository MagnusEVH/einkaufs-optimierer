// Artikel-Kachel: Name bleibt in der Karte, auch auf schmalen Handys.

import 'package:einkaufs_optimierer/core/widgets/item_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, Size size) => tester.pumpWidget(MaterialApp(
        home: Center(
          child: SizedBox.fromSize(
            size: size,
            child: ItemTile(icon: '🧈', name: 'Kerrygold', amount: '2×', onTap: () {}),
          ),
        ),
      ));

  testWidgets('zwei Kacheln je Reihe auf 360 px Breite: Name neben dem Icon, in der Karte', (tester) async {
    await pump(tester, const Size(160, 68));
    expect(tester.takeException(), isNull);
    final card = tester.getRect(find.byType(ItemTile)), name = tester.getRect(find.text('Kerrygold'));
    expect(name.bottom, lessThanOrEqualTo(card.bottom));
    expect(name.left, greaterThan(tester.getRect(find.text('🧈')).right));
  });

  testWidgets('volle Reihe: Name weiter unter dem Icon', (tester) async {
    await pump(tester, const Size(104, 110));
    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.text('Kerrygold')).top, greaterThan(tester.getRect(find.text('🧈')).top));
  });
}
