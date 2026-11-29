import 'package:einkaufs_optimierer/core/models/store.dart';
import 'package:einkaufs_optimierer/core/services/grundartikel.dart';
import 'package:einkaufs_optimierer/core/services/specialty_items.dart';
import 'package:einkaufs_optimierer/core/services/where_to_buy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Kueche? k(String s) => SpecialtyItem.find(s)?.kueche;

  test('Asiatische Artikel', () {
    for (final s in ['Kimchi', 'Reispapier', 'Miso', 'Misopaste', 'Fischsauce', 'Glasnudeln', 'Pak Choi', 'Gochujang']) {
      expect(k(s), Kueche.asiatisch, reason: s);
    }
  });

  test('Türkisch, osteuropäisch, afrikanisch, indisch, Balkan, Bio', () {
    expect(k('Sucuk'), Kueche.tuerkisch);
    expect(k('Ayran'), Kueche.tuerkisch);
    expect(k('Pelmeni'), Kueche.osteuropaeisch);
    expect(k('Kwass'), Kueche.osteuropaeisch);
    expect(k('Pierogi'), Kueche.osteuropaeisch);
    expect(k('Kochbananen'), Kueche.afrikanisch);
    expect(k('Ghee'), Kueche.indisch);
    expect(k('Ajvar'), Kueche.balkan);
    expect(k('Tempeh'), Kueche.bio);
  });

  test('Mehrzahl, Einzahl, Groß/klein, Umlaut-Umschreibung, "Bio" davor', () {
    expect(SpecialtyItem.find('kochbanane')?.name, 'Kochbananen');
    expect(SpecialtyItem.find('KIMCHI ')?.name, 'Kimchi');
    expect(SpecialtyItem.find('Salzgurke')?.name, 'Salzgurken');
    expect(SpecialtyItem.find('Kaffirlimettenblaetter')?.name, 'Kaffirlimettenblätter');
    expect(SpecialtyItem.find('Bio Tempeh')?.name, 'Tempeh');
    expect(SpecialtyItem.find("Za'atar")?.name, "Za'atar");
  });

  test('Alltagsartikel haben kein Merkmal', () {
    for (final s in ['Milch', 'Reis', 'Tofu', 'Sojasauce', 'Kokosmilch', 'Nudeln', 'Brot', 'x', '']) {
      expect(SpecialtyItem.find(s), isNull, reason: s);
    }
  });

  test('Spezialartikel gewinnt vor Grundartikel (Sushireis bleibt Sushireis, nicht Reis)', () {
    expect(Grundartikel.find('Sushireis')?.name, 'Reis', reason: 'Gegenprobe: Grundartikel allein fasst zusammen');
    for (final a in SpecialtyItem.all) {
      expect(canonicalProduct(a.name), a.name, reason: a.name);
    }
  });

  test('Vorschläge beim Tippen', () {
    expect(SpecialtyItem.search('kim').first.name, 'Kimchi');
    expect(SpecialtyItem.search('pel').map((e) => e.name), contains('Pelmeni'));
    expect(SpecialtyItem.search('k'), isEmpty);
  });

  test('Gemeldet und gesucht wird unter einem Namen', () {
    expect(canonicalProduct('  kimchi  '), 'Kimchi');
    expect(canonicalProduct('Pierogi'), 'Wareniki');
    expect(canonicalProduct('gurken'), 'Gurke');
    expect(canonicalProduct('Mein  Spezialsenf'), 'Mein Spezialsenf');
  });

  test('Küche → Ladentyp', () {
    expect(Kueche.asiatisch.chains, {SupermarketChain.asia});
    expect(Kueche.osteuropaeisch.nameFits('Polski Sklep'), isTrue);
    expect(Kueche.osteuropaeisch.nameFits('Mix Markt'), isTrue);
    expect(Kueche.osteuropaeisch.nameFits('Orient Market'), isFalse);
    expect(Kueche.tuerkisch.nameFits('Türkischer Supermarkt'), isTrue);
    expect(Kueche.bio.chains, {SupermarketChain.bio});
  });
}
