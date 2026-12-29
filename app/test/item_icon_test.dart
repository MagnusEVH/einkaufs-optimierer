// Artikelbilder: Zuordnung, Dateien, Marken, alte gespeicherte Werte.

import 'dart:io';

import 'package:einkaufs_optimierer/core/services/grundartikel.dart';
import 'package:einkaufs_optimierer/core/services/item_icons.dart';
import 'package:einkaufs_optimierer/core/widgets/item_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Set<String> _pngs(String dir) => {
      for (final f in Directory('assets/item_icons/$dir').listSync().whereType<File>())
        f.uri.pathSegments.last.replaceAll('.png', ''),
    };

void main() {
  test('Jeder Grundartikel und jede Warengruppe hat ein Bild in allen drei Größen', () {
    final icons = {
      for (final a in Grundartikel.all) a.name: a.icon,
      for (final c in [...ItemIcons.categories, ItemIcons.other]) c.name: c.icon,
    };
    for (final dir in ['', '2.0x', '3.0x']) {
      final files = _pngs(dir);
      icons.forEach((name, icon) {
        expect(icon, startsWith('bild:'), reason: name);
        expect(files, contains(icon.substring(5)), reason: '$name $dir');
      });
    }
  });

  test('Bilder und Zuordnung passen genau zusammen, nichts fehlt, nichts ist übrig', () {
    final source = ['item_icons', 'grundartikel'].map((f) => File('lib/core/services/$f.dart').readAsStringSync()).join();
    final used = RegExp("'bild:([a-z0-9-]+)'").allMatches(source).map((m) => m[1]!).toSet();
    for (final dir in ['', '2.0x', '3.0x']) {
      expect(_pngs(dir), used, reason: dir);
    }
  });

  test('Nudeln haben je Form ihr eigenes Bild', () {
    expect(ItemIcons.iconFor('Spaghetti'), 'bild:spaghetti');
    expect(ItemIcons.iconFor('Nudeln'), 'bild:nudeln');
    expect(ItemIcons.iconFor('Barilla Fusilli n. 98 500g'), 'bild:fusilli');
    expect(ItemIcons.iconFor('Nudeln · Barilla Spaghetti'), 'bild:spaghetti');
    expect(ItemIcons.iconFor('Schokolade · Milka Alpenmilch'), 'bild:schokolade');
  });

  test('iconFor ist nie leer, Unbekanntes bekommt die Tüte', () {
    for (final t in ['', ' ', 'Omas Geheimtipp', '???', '6 ×', ' · ']) {
      expect(ItemIcons.iconFor(t), 'bild:gruppe-sonstiges', reason: t);
    }
  });

  test('Marken: Bild und Warengruppe, das Wort daneben zählt zuerst', () {
    const cases = {
      'Frosch': ('allzweckreiniger', 'Drogerie & Haushalt'),
      'Frosch Spülmittel': ('spuelmittel', 'Drogerie & Haushalt'),
      'Frosch Zitrone': ('allzweckreiniger', 'Drogerie & Haushalt'),
      'Palmolive Milch & Honig': ('spuelmittel', 'Drogerie & Haushalt'),
      'WC-Ente': ('wc-reiniger', 'Drogerie & Haushalt'),
      'Weißer Riese': ('waschmittel', 'Drogerie & Haushalt'),
      'Head & Shoulders': ('shampoo', 'Drogerie & Haushalt'),
      'Dr. Best': ('zahnbuerste', 'Drogerie & Haushalt'),
      'Melitta Kaffeefilter': ('kaffeefilter', 'Drogerie & Haushalt'),
      'Hipp Banane': ('babynahrung', 'Baby'),
      'Sheba': ('katzenfutter', 'Tierbedarf'),
      'Barilla': ('spaghetti', 'Vorrat & Teigwaren'),
      'Knorr': ('fix-produkte', 'Vorrat & Teigwaren'),
      'Chio Chips Paprika': ('chips', 'Süßes & Snacks'),
      "Beck's": ('bier', 'Getränke & Kaffee'),
      'Kaffee · Dallmayr Prodomo': ('kaffee', 'Getränke & Kaffee'),
    };
    cases.forEach((text, want) {
      expect((ItemIcons.iconFor(text), ItemIcons.categoryFor(text).name), ('bild:${want.$1}', want.$2), reason: text);
    });
  });

  test('Mehrdeutige Marken: das bekannte Lebensmittel gewinnt', () {
    for (final (text, group) in [
      ('Cesar Wrap', Warengruppe.brot),
      ('Hähnchen Wrap Cesar', Warengruppe.fleisch),
      ('Haribo Frosch', Warengruppe.suess),
      ('Dove Schokolade', Warengruppe.suess),
      ('Augustiner Brot', Warengruppe.brot),
      ('Laktosefreie Kaffeesahne', Warengruppe.molkerei),
      ('Cesar', Warengruppe.tier),
      ('Augustiner', Warengruppe.getraenke),
    ]) {
      expect(ItemIcons.categoryFor(text).id, group, reason: text);
    }
  });
  test('Marken zählen nur als ganzes Wort', () {
    for (final t in ['Schweinshaxe', 'Haxe', 'Cesar Salat', 'Froschschenkel']) {
      expect(ItemIcons.categoryFor(t).id, isNot(anyOf(Warengruppe.drogerie, Warengruppe.tier)), reason: t);
    }
    for (final t in ['Xdash', 'Omob', 'Speed', 'Ajaxx']) {
      expect(ItemIcons.categoryFor(t).id, ItemIcons.other.id, reason: t);
    }
  });

  testWidgets('Alte Werte gehen weiter, unbekannte Bilder zeigen die Tüte', (tester) async {
    expect(ItemIcon.motifOf('nudel:penne'), 'penne');
    for (final old in ['bandnudeln', 'farfalle', 'fusilli', 'lasagne', 'makkaroni', 'nudeln', 'penne', 'spaetzle']) {
      expect(_pngs(''), contains(ItemIcon.motifOf('nudel:$old')), reason: old);
    }
    await tester.pumpWidget(const MaterialApp(home: Row(children: [ItemIcon('⛽', size: 20), ItemIcon('bild:gibt-es-nicht', size: 20)])));
    expect(find.text('⛽'), findsOneWidget);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final names = tester.widgetList<Image>(find.byType(Image)).map((i) => (i.image as AssetImage).assetName);
    expect(names, contains('assets/item_icons/gruppe-sonstiges.png'));
    expect(tester.getSize(find.byType(Image).first), const Size.square(24));
  });
}
