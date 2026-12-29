// Menge auf der Liste: Eingabe lesen, Namen kürzen, Packungen rechnen.

import 'package:einkaufs_optimierer/core/models/item_amount.dart';
import 'package:einkaufs_optimierer/core/models/product.dart';
import 'package:einkaufs_optimierer/core/services/catalog_service.dart';
import 'package:einkaufs_optimierer/core/services/item_icons.dart';
import 'package:flutter_test/flutter_test.dart';

Product _p(String name, {String? brand, double amount = 1, String unit = 'piece'}) =>
    Product(id: name, gtinBarcode: '', name: name, brand: brand, quantityAmount: amount, quantityUnit: unit);

void main() {
  group('Eingabe', () {
    void expectParsed(String input, String name, String label) {
      final p = parseItemInput(input);
      expect(p.name, name, reason: input);
      expect(p.amount.label, label, reason: input);
    }

    test('Ohne Menge: nur das Ding', () {
      expectParsed('Erdbeeren', 'Erdbeeren', '');
      expectParsed('  Milch 1,5 %  ', 'Milch 1,5 %', '');
      expectParsed('7Up', '7Up', '');
      // "X" am Wortanfang ist kein "mal"
      expectParsed('2 Xylit-Kaugummi', 'Xylit-Kaugummi', '2×');
    });
    test('Menge vorne', () {
      expectParsed('500 g Erdbeeren', 'Erdbeeren', '500 g');
      expectParsed('500g erdbeeren', 'Erdbeeren', '500 g');
      expectParsed('1,5 kg Kartoffeln', 'Kartoffeln', '1,5 kg');
      expectParsed('2 Liter Milch', 'Milch', '2 l');
      expectParsed('3 Äpfel', 'Äpfel', '3×');
      expectParsed('2x Milch', 'Milch', '2×');
      expectParsed('2 x Milch', 'Milch', '2×');
      expectParsed('2 Packungen Nudeln', 'Nudeln', '2 Packungen');
      expectParsed('1 Bund Petersilie', 'Petersilie', '1 Bund');
    });
    test('Menge hinten', () {
      expectParsed('Erdbeeren 500g', 'Erdbeeren', '500 g');
      expectParsed('Mehl 1 kg', 'Mehl', '1 kg');
      expectParsed('Milch x2', 'Milch', '2×');
      expectParsed('Sahne 200 ml', 'Sahne', '200 ml');
    });
    test('Anzahl mal Packungsgröße: Größe steht im Namen', () {
      expectParsed('Mineralwasser 6 × 1,5 l', 'Mineralwasser 1,5 l', '6×');
      expectParsed('Mineralwasser 6x1,5l', 'Mineralwasser 1,5 l', '6×');
      expectParsed('6 x 1,5 l Wasser', 'Wasser 1,5 l', '6×');
      expectParsed('6x1.5L Wasser', 'Wasser 1,5 l', '6×');
      expectParsed('Cola 6 x 330 ml', 'Cola 330 ml', '6×');
      expectParsed('2 x 500 g Nudeln', 'Nudeln 500 g', '2×');
      // Ohne Größe bleibt es die Anzahl
      expectParsed('6 x Wasser', 'Wasser', '6×');
      expectParsed('Wasser 1,5 l', 'Wasser', '1,5 l');
    });
    test('6 × 1,5 l Mineralwasser sind sechs Flaschen', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await CatalogService.loadCatalog();
      final p = parseItemInput('Mineralwasser 6 × 1,5 l');
      final wasser = CatalogService.matchRawText(p.name);
      expect(wasser?.name, contains('1,5L'));
      expect(packsNeeded(p.amount, wasser), 6);
      // Auch ohne zugeordnetes Produkt bleibt die Anzahl erhalten
      expect(packsNeeded(parseItemInput('3 x 400 g Unbekanntes').amount, null), 3);
      expect(ItemIcons.iconFor('Mineralwasser 1,5 l'), 'bild:wasser');
      expect(ItemIcons.iconFor('Nudeln 500 g'), 'bild:nudeln');
    });
    test('Einheit, die nach einem Wort aussieht, bleibt Name', () {
      expectParsed('2 Lauch', 'Lauch', '2×');
      expectParsed('Gurken', 'Gurken', '');
    });
    test('1500 g wird 1,5 kg, 1 Stück ist keine Angabe', () {
      expectParsed('1500 g Mehl', 'Mehl', '1,5 kg');
      expectParsed('1 Gurke', 'Gurke', '');
    });
  });

  group('Name auf der Liste', () {
    test('Größe, Prozent, Sortierung und Verpackung fallen weg, Marke bleibt', () {
      expect(genericName(_p('Erdbeeren 500g')), 'Erdbeeren');
      expect(genericName(_p('Skyr Vanille 500g', brand: 'Eigenmarke')), 'Skyr Vanille');
      expect(genericName(_p('Speisequark 20% 500g')), 'Speisequark');
      expect(genericName(_p('Freilandeier Gr. M/L 10er')), 'Freilandeier');
      expect(genericName(_p('Heinz Tomato Ketchup 500ml', brand: 'Heinz')), 'Heinz Tomato Ketchup');
      expect(genericName(_p('Coca-Cola Original 1,5L', brand: 'Coca-Cola')), 'Coca-Cola Original');
      expect(genericName(_p('Sprite 1,5L', brand: 'Sprite')), 'Sprite');
      expect(genericName(_p('Toilettenpapier 3-lagig 8x200 Blatt')), 'Toilettenpapier');
      expect(genericName(_p('Tempo Taschentücher 30x10er')), 'Tempo Taschentücher');
      expect(genericName(_p('Zitronen Netz 500g')), 'Zitronen');
      expect(genericName(_p('Gehackte Tomaten Dose 400g')), 'Gehackte Tomaten');
      expect(genericName(_p('Kamillentee 25 Beutel')), 'Kamillentee');
      expect(genericName(_p('Alufolie 30m')), 'Alufolie');
      expect(genericName(_p('Spaghetti No. 5 500g')), 'Spaghetti No. 5');
    });
    test('Alle Katalog-Produkte haben einen sinnvollen Namen', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await CatalogService.loadCatalog();
      for (final p in CatalogService.products) {
        final g = genericName(p);
        expect(g.trim(), isNotEmpty, reason: p.name);
        expect(RegExp(r'\d+\s*(g|ml|kg)\b').hasMatch(g), isFalse, reason: '${p.name} → $g');
      }
    });
  });

  group('Packungen', () {
    final schale = _p('Erdbeeren 500g', amount: 500, unit: 'g');
    final milch = _p('Milch 1L', amount: 1, unit: 'l');
    test('Gewicht und Volumen werden auf Packungen gerundet', () {
      expect(packsNeeded(const ItemAmount(750, AmountUnit.g), schale), 2);
      expect(packsNeeded(const ItemAmount(500, AmountUnit.g), schale), 1);
      expect(packsNeeded(const ItemAmount(1, AmountUnit.kg), schale), 2);
      expect(packsNeeded(const ItemAmount(100, AmountUnit.g), schale), 1);
      expect(packsNeeded(const ItemAmount(2.5, AmountUnit.l), milch), 3);
    });
    test('Eier zählen einzeln, Toilettenpapier als Packung', () {
      final eier = _p('Frische Eier Bodenhaltung Gr. M/L 10er', amount: 10, unit: 'piece');
      final rollen = _p('Toilettenpapier 3-lagig 10x220 Blatt', amount: 10, unit: 'piece');
      expect(packsNeeded(const ItemAmount(6, AmountUnit.stk), eier), 1);
      expect(packsNeeded(const ItemAmount(12, AmountUnit.stk), eier), 2);
      expect(packsNeeded(const ItemAmount(2, AmountUnit.pck), eier), 2);
      expect(packsNeeded(const ItemAmount(2, AmountUnit.stk), rollen), 2);
    });
    test('Stück, Packung, keine Angabe und unpassende Einheit', () {
      expect(packsNeeded(ItemAmount.none, schale), 1);
      expect(packsNeeded(const ItemAmount(3, AmountUnit.stk), schale), 3);
      expect(packsNeeded(const ItemAmount(2, AmountUnit.pck), milch), 2);
      expect(packsNeeded(const ItemAmount(500, AmountUnit.g), milch), 1);
      expect(packsNeeded(const ItemAmount(500, AmountUnit.g), null), 1);
    });
  });

  group('Milliliter und Gramm bei flüssigen Milchprodukten', () {
    test('Eingabe bis Packung mit dem echten Katalog', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await CatalogService.loadCatalog();
      // Eingabe → (Produkt im Katalog, Packungen)
      const cases = {
        '400 ml Sahne': ('Schlagsahne 30% 200g', 2),
        '200 ml Sahne': ('Schlagsahne 30% 200g', 1),
        '250 ml Schlagsahne': ('Schlagsahne 30% 200g', 2),
        '1 l Sahne': ('Schlagsahne 30% 200g', 5),
        '400 ml Saure Sahne': ('Saure Sahne 10% 200g', 2),
        '400 ml Schmand': ('Schmand 24% 200g', 2),
        '300 ml Crème Fraîche': ('Crème Fraîche 150g', 2),
        '1 l Naturjoghurt': ('Naturjoghurt 3,5% 500g', 2),
        '2 kg Milch': ('Frische Vollmilch 3,5% 1L', 2),
        // Alles andere bleibt bei einer Packung
        '1 l Mehl': ('Weizenmehl Type 405 1kg', 1),
        '2 l Erdbeeren': ('Erdbeeren 500g', 1),
        '2 kg Olivenöl': ('Natives Olivenöl Extra 750ml', 1),
      };
      final wrong = <String>[];
      cases.forEach((input, want) {
        final parsed = parseItemInput(input);
        final p = CatalogService.matchRawText(parsed.name);
        final got = (p?.name, packsNeeded(parsed.amount, p));
        if (got != want) wrong.add('$input: $got statt $want');
      });
      expect(wrong, isEmpty);
    });
    test('Im ganzen Katalog trifft es nur flüssige Milchprodukte und Pflanzendrinks', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await CatalogService.loadCatalog();
      final hits = <String>{};
      for (final p in CatalogService.products) {
        // Zehn Packungen in der jeweils anderen Einheit
        final other = switch (p.quantityUnit) {
          'g' => AmountUnit.ml,
          'kg' => AmountUnit.l,
          'ml' => AmountUnit.g,
          'l' => AmountUnit.kg,
          _ => null,
        };
        if (other == null) continue;
        final n = packsNeeded(ItemAmount(p.quantityAmount * 10, other), p);
        expect(n, anyOf(1, 10), reason: p.name);
        if (n == 10) hits.add(genericName(p));
      }
      expect(hits, {
        'Skyr Natur', 'Skyr Vanille', 'Ísey Skyr Erdbeere', //
        'Frische Vollmilch', 'H-Vollmilch', 'Frische fettarme Milch', 'H-Milch fettarm', 'Bio Frische Milch',
        'Bärenmarke Frische Alpenmilch', 'Oatly Hafermilch Barista', 'Bio Haferdrink Natur', 'Bio Sojadrink Natur',
        'Magerquark', 'Speisequark', 'Bio Magerquark',
        'Naturjoghurt', 'Griechischer Joghurt', 'Zott Sahnejoghurt Erdbeer', 'Activia Natur',
        'Schmand', 'Saure Sahne', 'Schlagsahne', 'Crème Fraîche',
      });
    });
    test('Angebote ohne Warengruppe: der Name entscheidet', () {
      int packs(String name) => packsNeeded(const ItemAmount(400, AmountUnit.ml), _p(name, amount: 200, unit: 'g'));
      for (final n in ['Weihenstephan Schlagsahne', 'Kochsahne', 'Müller Joghurt mit der Ecke', 'Joghurt Schoko', 'Buttermilch', 'Creme fraiche', 'SCHMAND']) {
        expect(packs(n), 2, reason: n);
      }
      for (final n in [
        'Milka Alpenmilch', 'Ritter Sport Joghurt', 'Vollmilchschokolade', 'Vollmilch Schokolade', 'Milchreis Zimt', //
        'Milchbrötchen', 'Sahnesteif', 'Sahne-Bonbons', 'Joghurt-Dressing', 'Heringsfilets in Sahne', 'Müsli mit Joghurt',
        'Folgemilch', 'Bio Pre Milch', 'Milchpulver', 'Duschgel Mandelmilch', 'Sonnenmilch', 'Butter', 'Frischkäse',
      ]) {
        expect(packs(n), 1, reason: n);
      }
    });
  });

  test('Plus/Minus in Schritten der Einheit, über Grenzen hinweg', () {
    expect(const ItemAmount(950, AmountUnit.g).stepBy(1).label, '1 kg');
    expect(const ItemAmount(1, AmountUnit.kg).stepBy(-1).label, '500 g');
    expect(const ItemAmount(50, AmountUnit.g).stepBy(-1).label, '50 g');
    // "1 Stück" ausdrücklich gewählt bleibt sichtbar (Knopf "Stück" tut etwas)
    expect(const ItemAmount(2, AmountUnit.stk).stepBy(-1).label, '1×');
    expect(const ItemAmount(1, AmountUnit.stk).isDefault, isFalse);
    expect(ItemAmount.none.stepBy(1).label, '2×');
  });
}
