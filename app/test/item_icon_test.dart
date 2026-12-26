import 'dart:io';

import 'package:einkaufs_optimierer/core/services/grundartikel.dart';
import 'package:einkaufs_optimierer/core/services/item_icons.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Nur Spaghetti haben das Spaghetti-Icon, andere Nudeln ihr eigenes', () {
    expect(ItemIcons.iconFor('Spaghetti'), '🍝');
    expect(ItemIcons.iconFor('Nudeln'), 'nudel:nudeln');
    expect(ItemIcons.iconFor('Penne'), 'nudel:penne');
    expect(ItemIcons.iconFor('Barilla Fusilli n. 98 500g'), 'nudel:fusilli');
    expect(ItemIcons.iconFor('Lasagne'), 'nudel:lasagne');
  });

  test('Jedes eigene Icon ist in allen drei Größen da', () {
    final quellen = ['item_icons', 'grundartikel'].map((f) => File('lib/core/services/$f.dart').readAsStringSync()).join();
    final namen = RegExp("'nudel:([a-z]+)'").allMatches(quellen).map((m) => m[1]!).toSet();
    expect(namen, isNotEmpty);
    for (final n in namen) {
      for (final d in ['', '2.0x/', '3.0x/']) {
        expect(File('assets/item_icons/$d$n.png').existsSync(), isTrue, reason: '$d$n');
      }
    }
    expect(Grundartikel.exact('Nudeln')?.icon, 'nudel:nudeln');
  });
}
