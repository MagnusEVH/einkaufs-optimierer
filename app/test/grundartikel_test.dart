// Alltagsartikel wie bei Bring!: Gurke, Klopapier & Co. gelten als bekannt
// (Icon, Warengruppe), auch ohne Preis. "Bitte prüfen" nur bei Widerspruch.

import 'package:einkaufs_optimierer/core/models/list_item.dart';
import 'package:einkaufs_optimierer/core/models/product.dart';
import 'package:einkaufs_optimierer/core/services/grundartikel.dart';
import 'package:einkaufs_optimierer/core/services/item_icons.dart';
import 'package:einkaufs_optimierer/features/shopping_list/shopping_list_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

ShoppingListItem _free(String text, {Product? p}) =>
    ShoppingListItem(id: text, listId: 'l', rawText: text, matchedProduct: p);

void main() {
  test('Alltagsartikel werden erkannt: Mehrzahl, Synonyme, Umlaute, zusammengesetzt, Bio', () {
    final cases = {
      'Gurke': 'Gurke',
      'gurken': 'Gurke',
      'Salatgurke': 'Gurke',
      'Möhren': 'Möhren',
      'Moehren': 'Möhren',
      'Karotte': 'Möhren',
      'Klopapier': 'Toilettenpapier',
      'Toilettenpapier': 'Toilettenpapier',
      'Bio Eier': 'Eier',
      'Ei': 'Eier',
      'Backpapier': 'Backpapier',
      'Katzenfutter': 'Katzenfutter',
      'Spülmaschinentabs': 'Spülmaschinentabs',
      'Rote Bete': 'Rote Bete',
      'Orangensaft': 'Orangensaft',
      'Pfirsichsaft': 'Saft',
      'Erdnussbutter': 'Erdnussbutter',
      'Kokosmilch': 'Kokosmilch',
      'Monster': 'Energydrink',
    };
    cases.forEach((text, name) => expect(Grundartikel.find(text)?.name, name, reason: text));
  });

  test('Unbekanntes und Mehrwort-Produktnamen bleiben den Wortregeln überlassen', () {
    expect(Grundartikel.find('Xylophon'), isNull);
    expect(Grundartikel.find('Geschenk für Oma'), isNull);
    expect(Grundartikel.find('ein'), isNull, reason: 'nicht Eier');
    expect(Grundartikel.find('Skyr Erdbeere 170g'), isNull, reason: 'Joghurt, nicht Obst');
  });

  test('Katalog ist sauber: Namen eindeutig, jede Warengruppe gibt es', () {
    final names = Grundartikel.all.map((a) => a.name.toLowerCase()).toList();
    expect(names.toSet().length, names.length);
    final cats = {for (final c in ItemIcons.categories) c.id};
    for (final a in Grundartikel.all) {
      expect(cats, contains(a.category), reason: a.name);
    }
    expect(Grundartikel.all.length, greaterThan(200));
  });

  test('Icon und Warengruppe kommen aus dem Katalog', () {
    expect(ItemIcons.iconFor('Klopapier'), 'bild:toilettenpapier');
    expect(ItemIcons.categoryFor('Katzenfutter').name, 'Tierbedarf');
    expect(ItemIcons.categoryFor('Pommes').name, 'Tiefkühl');
    expect(ItemIcons.categoryFor('Backpulver').name, 'Gewürze & Backen');
    expect(ItemIcons.categoryFor('Windeln').name, 'Baby');
  });

  test('Kein "Bitte prüfen" für Alltagsartikel ohne Preis und freien Text, nur bei Widerspruch', () {
    for (final t in ['Gurke', 'Klopapier', 'Backpapier', 'Geschenk für Oma', 'Xylophon']) {
      expect(itemNeedsCheck(_free(t)), isFalse, reason: t);
    }
    const thunfisch = Product(
      id: 't',
      gtinBarcode: '1',
      name: 'Thunfisch in eigenem Saft 185g',
      categoryId: Warengruppe.vorrat,
      prices: {'lidl': 199},
    );
    expect(itemNeedsCheck(_free('saft', p: thunfisch)), isTrue, reason: 'Saft ist Getränk, nicht Vorrat');
    expect(itemNeedsCheck(_free(thunfisch.name, p: thunfisch)), isFalse);
  });

  test('Vorschläge beim Tippen', () {
    expect(Grundartikel.search('klo').map((a) => a.name), contains('Toilettenpapier'));
    expect(Grundartikel.search('gur').first.name, 'Gurke');
    expect(Grundartikel.search('k'), isEmpty);
  });

  testWidgets('Liste: "klo" tippen, Toilettenpapier antippen, steht normal in Drogerie', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: ShoppingListScreen())));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'klo');
    await tester.pump();
    expect(find.byKey(const Key('suggestion_Toilettenpapier')), findsOneWidget);
    await tester.tap(find.byKey(const Key('suggestion_Toilettenpapier')));
    await tester.pumpAndSettle();
    expect(find.text('Toilettenpapier'), findsWidgets);
    expect(find.textContaining('Bitte prüfen'), findsNothing);
    expect(find.text('Drogerie & Haushalt'), findsOneWidget);
  });

  test('jeder Name und jedes Synonym führt zum eigenen Artikel, nichts doppelt', () {
    for (final a in Grundartikel.all) {
      for (final k in [a.name, ...a.synonyms]) {
        expect(Grundartikel.find(k)?.name, a.name, reason: k);
      }
    }
  });

  test('Klöße, Fleisch und Regionales stehen als eigene Artikel in der Liste', () {
    const cases = {
      'Klöße': 'Klöße',
      'Klösse': 'Klöße',
      'Knödel': 'Klöße',
      'Semmelknödel': 'Semmelknödel',
      'Gulasch': 'Gulasch',
      'Rouladen': 'Rouladen',
      'Schnitzel': 'Schnitzel',
      'Kassler': 'Kasseler',
      'Schweinshaxe': 'Eisbein',
      'Hähnchenbrust': 'Hähnchenbrust',
      'Faschiertes': 'Hackfleisch',
      'Topfen': 'Quark',
      'Bratensoße': 'Bratensauce',
    };
    cases.forEach((typed, name) {
      expect(Grundartikel.find(typed)?.name, name, reason: typed);
      expect(Grundartikel.search(typed).first.name, name, reason: typed);
    });
    expect(Grundartikel.search('Klöse').first.name, 'Klöße', reason: 'Tippfehler');
    // Wortende führt nicht in die Irre
    expect(Grundartikel.find('Leberkäse')?.category, Warengruppe.fleisch);
    expect(Grundartikel.find('Kartoffelsalat')?.name, 'Kartoffelsalat');
    expect(Grundartikel.find('Seezunge')?.name, 'Scholle');
  });
}
