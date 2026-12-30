// Neue Hilfen aus den Korrekturen der Nachtschicht-Funde: Größe im Namen,
// Bon in zwei Büchern, Belege seitenweise laden.

import 'package:einkaufs_optimierer/core/models/item_amount.dart';
import 'package:einkaufs_optimierer/core/models/product.dart';
import 'package:einkaufs_optimierer/core/models/purchase.dart';
import 'package:einkaufs_optimierer/core/services/expense_service.dart';
import 'package:flutter_test/flutter_test.dart';

Product _p(String name, double amount, String unit) =>
    Product(id: name, gtinBarcode: '', name: name, quantityAmount: amount, quantityUnit: unit);

Purchase _b(String id, String? book) => Purchase(
    id: id, householdId: book, boughtOn: DateTime(2026, 12, 1), chain: 'rewe', totalCents: 1, lines: const [], updatedAt: DateTime(2026, 12, 1));

void main() {
  test('Kleine Packungen werden zur großen verrechnet', () {
    int packs(String input, Product p) {
      final i = parseItemInput(input);
      return packsNeeded(i.amount, p, name: i.name);
    }

    final saft = _p('Orangensaft 1L', 1, 'l');
    expect(packs('Orangensaft 6 x 200 ml', saft), 2);
    expect(packs('6 x 200 ml Orangensaft', saft), 2);
    expect(packs('Hackfleisch 3 x 200 g', _p('Hackfleisch gemischt 500g', 500, 'g')), 2);
    expect(packs('Cola 6 x 0,33 l', _p('Cola 1,5L', 1.5, 'l')), 2);
    expect(packs('6 x 1,5 l Wasser', _p('Mineralwasser 1,5L', 1.5, 'l')), 6);
    expect(packs('2 x 200 ml Sahne', _p('Schlagsahne 200g', 200, 'g')), 2);
    // Gleiche Größe im Produktnamen, Katalog rechnet mit Abtropfgewicht
    expect(packs('2 x 185 g Thunfisch', _p('Thunfisch 185g', 140, 'g')), 2);
    expect(packs('3 x Saft', saft), 3);
    expect(withoutSize('Butter 250 g'), 'Butter');
    expect(withoutSize('Cola 0'), 'Cola 0');
  });

  test('Derselbe Bon in zwei Büchern bekommt zwei IDs, im selben Buch dieselbe', () {
    String id(String? book, List<Purchase> have) => PurchaseBuilder.idForBook('a', book, have);
    expect(id('wg', []), 'a');
    expect(id('wg', [_b('a', 'wg')]), 'a');
    final second = id('wg', [_b('a', null)]);
    expect(second, isNot('a'));
    expect(id('wg', [_b('a', null), _b(second, 'wg')]), second);
    expect(id('wg', [_b(second, 'wg')]), second, reason: 'persönlicher Beleg inzwischen gelöscht');
    expect(id(null, [_b('a', null), _b(second, 'wg')]), 'a');
  });

  test('Alle Belege laden, auch über 1000', () async {
    final all = [for (var i = 0; i < 2400; i++) {'id': '$i'}];
    var calls = 0;
    final got = await SupabaseExpenseRemote.allPages((from, to) async {
      calls++;
      return all.skip(from).take(to - from + 1).toList();
    });
    expect((got.length, calls), (2400, 3));
  });
}
