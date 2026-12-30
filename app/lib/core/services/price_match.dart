// app/lib/core/services/price_match.dart
//
// Ordnet fremde Produktnamen (Open Prices, Prospekte) dem Katalog zu.
//
// Gleiche Strichcodes gibt es kaum in zwei Ketten: "Skyr Natur" heißt bei Lidl
// Milbona, bei REWE ja!, bei ALDI Milsani. Vergleichen lässt sich also nur, wenn
// verschiedene Eigenmarken sicher auf dasselbe Katalogprodukt fallen. Falsche
// Treffer sind schlimmer als fehlende, deshalb müssen ALLE Bedingungen passen:
//
// 1. gleiche Packungsgröße (±5 %), bei Eiern gleiche Stückzahl,
// 2. gleiche Bio-Eigenschaft; Bio steckt oft nur in der Marke ("REWE Bio"),
// 3. Marke: Eigenmarken-Produkte nur von bekannten Handelsmarken, Marken-
//    produkte nur von genau dieser Marke; frisches Obst und Gemüse egal,
// 4. ohne die Marke bleibt genau eine der erlaubten Bezeichnungen übrig, kein
//    Wort zu viel ("Skyr Natur Himbeere" passt nicht),
// 5. Fettgehalt, Kakaoanteil und Mehltype passen, wo sie die Ware bestimmen,
// 6. am Ende passt genau ein Katalogprodukt.
//
// Fehlt eine Bezeichnung, eine Zeile in [_rules] ergänzen und [matcherVersion]
// erhöhen (sonst nutzt die App ihre gespeicherte Zuordnung weiter).
// Geprüfte Strichcodes (ean_match.dart) gehen vor, dort muss nur die Größe passen.

import '../models/product.dart';
import 'catalog_service.dart';
import 'ean_match.dart';

/// Bei jeder Änderung an Regeln oder Marken erhöhen.
const matcherVersion = 4;

/// "500 g" → (500, g), "1,5 l" → (1500, ml), "1 kg" → (1000, g); sonst null.
({double amount, String base})? parseQuantity(String? text) {
  if (text == null) return null;
  final m = _quantity.firstMatch(text);
  if (m == null) return null;
  final n = double.parse(m.group(1)!.replaceAll(',', '.'));
  return switch (m.group(2)!.toLowerCase()) {
    'kg' => (amount: n * 1000, base: 'g'),
    'g' => (amount: n, base: 'g'),
    'l' => (amount: n * 1000, base: 'ml'),
    'cl' => (amount: n * 10, base: 'ml'),
    _ => (amount: n, base: 'ml'),
  };
}

final _quantity = RegExp(r'^\s*(\d+(?:[.,]\d+)?)\s*(kg|g|l|ml|cl)\s*$', caseSensitive: false);

/// Gleiche Packungsgröße wie das Katalogprodukt (±5 %)? Stück zählt nie.
bool sameSize(Product p, String? quantity) =>
    _sameSize(parseQuantity('${p.quantityAmount} ${p.quantityUnit}'), parseQuantity(quantity));

bool _sameSize(({double amount, String base})? c, ({double amount, String base})? q) {
  if (q == null || c == null || q.base != c.base || c.amount <= 0) return false;
  return (q.amount - c.amount).abs() <= c.amount * 0.05;
}

/// Sicheres Katalogprodukt für eine fremde Bezeichnung, sonst null.
Product? matchProduct({String? name, String? brand, String? quantity, String? ean}) {
  final known = _byEan(ean, quantity);
  if (known != null) return known;
  if (name == null) return null;
  final row = _Row(name, brand, quantity);
  Product? hit;
  for (final e in _compiled()) {
    if (!e.accepts(row)) continue;
    if (hit != null) return null; // mehrdeutig
    hit = e.product;
  }
  return hit;
}

/// Produkt zu einem geprüften Strichcode. Nennt die Zeile eine andere Größe als
/// der Katalog (Packung verkleinert), zählt der Strichcode nicht.
Product? _byEan(String? ean, String? quantity) {
  final name = eanToCatalogName[ean];
  if (name == null) return null;
  for (final e in _compiled()) {
    if (e.product.name != name) continue;
    final q = parseQuantity(quantity);
    return q == null || e.size == null || _sameSize(e.size, q) ? e.product : null;
  }
  return null;
}

/// Kennung für gespeicherte Zuordnungen: ändert sich mit Regeln und Katalog.
String matchStamp() {
  var h = matcherVersion;
  for (final p in CatalogService.products) {
    for (final c in '${p.id}${p.name}${p.quantityAmount}${p.quantityUnit}'.codeUnits) {
      h = (h * 31 + c) & 0x3fffffff;
    }
  }
  return '$matcherVersion-$h';
}

// ── Text vereinheitlichen ───────────────────────────────────────────────────

const _folds = {
  'ä': 'a', 'ö': 'o', 'ü': 'u', 'ß': 'ss', 'é': 'e', 'è': 'e', 'ê': 'e', 'á': 'a', 'à': 'a', 'â': 'a', //
  'í': 'i', 'ì': 'i', 'î': 'i', 'ó': 'o', 'ò': 'o', 'ô': 'o', 'ú': 'u', 'ù': 'u', 'û': 'u', 'ç': 'c', 'ñ': 'n',
};
final _foldable = RegExp('[${_folds.keys.join()}]');
final _nonWord = RegExp(r'[^a-z0-9]+');
String _fold(String s) => s.toLowerCase().replaceAllMapped(_foldable, (m) => _folds[m[0]]!);

/// Nur Buchstaben und Ziffern: "Gut & Günstig" → "gutgunstig".
String _compact(String s) => _fold(s).replaceAll(_nonWord, '');

final _percent = RegExp(r'(\d+(?:[.,]\d+)?)\s*%\s*(?:fett(?:gehalt)?|kakao|cacao)?(?:\s*i\.?\s*tr\.?)?', caseSensitive: false);
final _sizeText = RegExp(r'\b\d+(?:[.,]\d+)?\s*(?:x\s*\d+(?:[.,]\d+)?\s*)?(?:g|kg|ml|cl|l|er|st|stk|stuck)\b');
final _hMilk = RegExp(r'\bh[\s-]+(?=(?:voll)?milch)');
final _digits = RegExp(r'^\d+$');

// Wörter ohne Aussage über die Ware
const _noise = {
  'fett', 'fettgehalt', 'kl', 'klasse', 'guteklasse', 'mit', 'und', 'der', 'die', 'das', 'im', 'in', 'aus', 'von', 'zum', 'alla', 'di', //
  'no', 'nr', 'typ', 'type', 'neu', 'pack', 'packung', 'dose', 'glas', 'a', 'n', 'g', 'l', 'x',
};
const _spelling = {
  'jogurt': 'joghurt', 'yoghurt': 'joghurt', 'mozarella': 'mozzarella', 'spagetti': 'spaghetti', 'fussili': 'fusilli', 'broccoli': 'brokkoli', //
};

List<String> _words(String text) {
  final clean = _fold(text.replaceAll(_percent, ' ')).replaceAll(_sizeText, ' ').replaceAll(_hMilk, 'h');
  return [
    for (final t in clean.split(_nonWord))
      if (t.isNotEmpty && !_noise.contains(t) && !_digits.hasMatch(t)) _spelling[t] ?? t,
  ];
}

/// Reihenfolge und Zusammenschreibung sind egal: "Basmati Reis" = "Basmatireis",
/// "Haferflocken kernig" = "kernig Haferflocken".
Set<String> _keys(List<String> words) => {words.join(), ([...words]..sort()).join(' ')};

// ── Marken ──────────────────────────────────────────────────────────────────

/// Namen der Händler selbst. Allein ("Kaufland") heißt das Eigenmarke, neben
/// einer fremden Marke ("EDEKA, Barilla") sagt es nichts.
const _retailers = {
  'aldi', 'aldinord', 'aldisud', 'lidl', 'netto', 'nettomd', 'nettomarkendiscount', 'rewe', 'edeka', 'kaufland', 'penny', 'dm', //
  'rossmann', 'norma',
};

/// Bio-Handelsmarken: machen die Ware zu Bio, auch wenn der Name es nicht sagt.
const _bioBrands = {
  'rewebio', 'dmbio', 'enerbio', 'biobio', 'gutbio', 'gobio', 'edekabio', 'kauflandbio', 'biokaufland', 'kbio', 'naturgut', 'biosonne', //
  'lidlbio', 'biotrend', 'aldibio', 'bioaldi', 'nettobio',
};

/// Bio-Marken, die keine Handelsmarken sind.
const _otherBio = {'bio', 'demeter', 'alnatura', 'dennree', 'denree', 'andechsernatur'};

/// Übliche Handelsmarken der Einstiegs- und Mittelklasse. Bewusst nicht dabei:
/// Premium- und Regionallinien (Feine Welt, Lieblings, Deluxe, Herzstücke) –
/// deren Preis ist nicht der Eigenmarkenpreis.
const _ownBrands = {
  // REWE, Penny
  'ja', 'rewebestewahl', 'bestewahl', 'milprima', //
  // Lidl
  'milbona', 'combino', 'crownfield', 'vemondo', 'baresa', 'kania', 'belbake', 'alesto', 'snackday', 'solevita', 'freeway', 'saskia', //
  'lordnelson', 'bellarom', 'fincarre', 'sondey', 'grafschafter', 'chefselect', 'dulano', 'nixe', 'oaklands', 'landjunker', 'metzgerfrisch', //
  'w5', 'formil', 'cien', 'dentalux', 'floralys', 'maribel', 'misterchoc', 'goldensun', 'perlenbacher', 'vitador', 'pilos', 'italiamo', //
  // ALDI
  'milsani', 'ricemarket', 'cucina', 'cucinanobile', 'delikato', 'goldahren', 'landfreude', 'knusperone', 'barissimo', 'choceur', //
  'sunsnacks', 'river', 'bellasan', 'karlskrone', 'karlsquell', 'quellbrunn', 'alio', 'tandil', 'almare', 'guldenhof', 'meinemetzgerei', //
  // Netto Marken-Discount (nicht frija und La Campagna: dänische Kette Netto)
  'gutesland', 'mondoitaliano', 'clarkys', 'biscoteria', 'kornmuhle', 'besteernte', 'markttag', 'hofmaier', 'farmlander', //
  'genusswelt', 'stardrink', 'naturalis', 'vegola', 'cafet', 'schokoliebe', 'vomland', 'seagold', 'satori', 'priva', 'carat', //
  'brotland', 'schloss', //
  // dm, Rossmann
  'denkmit', 'balea', 'baleamen', 'dontodent', 'profissimo', 'sanftsicher', 'domol', 'isana', 'prokudent', 'alouette', //
  // EDEKA, Kaufland (derzeit ohne Preisvergleich, schadet nicht)
  'gutgunstig', 'gutundgunstig', 'kclassic', 'kauflandclassic', 'kauflandkclassic', 'bevola',
};

/// Dosen- und Tiefkühlmarken: "Erdbeeren" davon sind kein frisches Obst.
/// Demeter ist teurer als normales Bio.
const _notFresh = {'harvestbest', 'besteernte', 'kclassic', 'freshona', 'demeter', 'greenland', 'frosta', 'iglo', 'bonduelle'};

class _Row {
  final ({double amount, String base})? size;
  final Set<String> brands; // verdichtet
  final List<String> _nameWords;
  final String nameCompact;
  final double? percent;
  final int? flourType;
  final int? count;
  late final bool bio;

  /// Von einer bekannten Handelsmarke.
  late final bool own;

  /// Name ohne Handelsmarke und Händler.
  late final Set<String> ownKeys;
  late final Set<String> rawKeys;

  _Row(String name, String? brand, String? quantity)
      : size = parseQuantity(quantity),
        brands = {
          for (final b in (brand ?? '').replaceAll(RegExp(r'\([^)]*\)'), ' ').split(RegExp(r'[,/]')))
            if (_compact(b).isNotEmpty) _compact(b),
        },
        _nameWords = _words(name),
        nameCompact = _compact(name),
        percent = _number(_percent.firstMatch(name)?.group(1)),
        flourType = int.tryParse(RegExp(r'\b(405|550|630|812|1050|1600)\b').firstMatch(name)?.group(1) ?? ''),
        count = _countOf(name) {
    final nameTokens = _fold(name).split(_nonWord).where((t) => t.isNotEmpty).toList();
    final brandTokens = _fold(brand ?? '').split(_nonWord);
    bio = nameTokens.any((t) => t == 'bio' || t.startsWith('biolog') || t == 'demeter' || _bioBrands.contains(t)) ||
        brandTokens.contains('bio') ||
        brands.any((b) => _bioBrands.contains(b) || _otherBio.contains(b));

    // Handelsmarke auch, wenn sie nur vorn im Namen steht ("ja! Milchreis")
    var ownWords = 0;
    for (var n = 1; n <= 3 && n <= nameTokens.length; n++) {
      if (_isOwn(nameTokens.take(n).join())) ownWords = n;
    }
    final known = brands.where(_isOwn).toSet();
    final foreign = brands.where((b) => !_isOwn(b) && !_retailers.contains(b) && b != 'bio');
    own = known.isNotEmpty || ownWords > 0 || (brands.isNotEmpty && foreign.isEmpty);

    var words = _nameWords.where((w) => w != 'bio').toList();
    rawKeys = _keys(words);
    if (ownWords > 0) {
      final lead = nameTokens.take(ownWords).toSet();
      words = words.where((w) => !lead.contains(w)).toList();
    }
    ownKeys = _keys(words.where((w) => !_retailers.contains(w) && !known.contains(w)).toList());
  }

  static bool _isOwn(String b) => _ownBrands.contains(b) || _bioBrands.contains(b);

  static double? _number(String? s) => s == null ? null : double.tryParse(s.replaceAll(',', '.'));

  /// Stückzahl vorn oder als "10er"/"10 Stück": "10 frische Eier" → 10.
  static int? _countOf(String name) {
    final s = _fold(name);
    if (RegExp(r'^\s*zehn\b').hasMatch(s)) return 10;
    final m = RegExp(r'^\s*(\d{1,2})\s+[a-z]').firstMatch(s) ?? RegExp(r'\b(\d{1,2})\s*(?:er|stuck|stk)\b').firstMatch(s);
    return m == null ? null : int.parse(m.group(1)!);
  }

  /// Name ohne eine bestimmte Marke ("Milka Alpenmilch" → "alpenmilch").
  Set<String> keysWithout(String brand) {
    final words = _nameWords.where((w) => w != 'bio' && !_retailers.contains(w)).toList();
    // zusammenhängende Wortfolge, die verdichtet die Marke ergibt
    for (var i = 0; i < words.length; i++) {
      for (var n = 1; n <= 4 && i + n <= words.length; n++) {
        if (words.sublist(i, i + n).join() == brand) return _keys([...words.take(i), ...words.skip(i + n)]);
      }
    }
    return _keys(words);
  }
}

// ── Regeln je Katalogprodukt ────────────────────────────────────────────────

class _Rule {
  /// Erlaubte Bezeichnungen (ohne Marke), getrennt mit "|". Leer = nur Marke.
  final String names;

  /// Markenprodukt: verdichtete Marke(n), eine davon muss vorkommen.
  final List<String> brands;

  /// Erlaubter Prozentwert; [needsPercent] = ohne Angabe kein Treffer.
  final double? min, max;
  final bool needsPercent;

  /// Frisches Obst und Gemüse: Marke egal.
  final bool fresh;

  /// Mehltype, die dastehen muss.
  final int? flour;

  /// Stückzahl statt Gewicht (Eier).
  final int? count;
  const _Rule(this.names,
      {this.brands = const [], this.min, this.max, this.needsPercent = false, this.fresh = false, this.flour, this.count});
}

const _magerquark = _Rule('magerquark|speisequark magerstufe|quark magerstufe|speisequark mager|frischer magerquark', max: 0.5);
const _mozzarella = _Rule('mozzarella|mozzarella kugel|mozzarella classic|mozzarella natur');
const _oliveOil = _Rule('natives olivenöl extra|olivenöl extra nativ|natives olivenöl extra aus griechenland|natives olivenöl extra aus italien');

/// Katalogname → Regel. Ohne Eintrag gilt nur der Katalogname selbst.
const _rules = <String, _Rule>{
  // Obst und Gemüse
  'Bananen': _Rule('bananen|banane', fresh: true),
  'Bio Bananen': _Rule('bananen|banane', fresh: true),
  'Äpfel Gala': _Rule('äpfel gala|apfel gala|tafeläpfel gala', fresh: true),
  'Bio Äpfel Topaz': _Rule('äpfel topaz|apfel topaz|tafeläpfel topaz', fresh: true),
  'Rispentomaten': _Rule('rispentomaten|tomaten rispe', fresh: true),
  'Cherrytomaten 250g': _Rule('cherrytomaten|kirschtomaten', fresh: true),
  'Bio Cherrytomaten 250g': _Rule('cherrytomaten|kirschtomaten', fresh: true),
  'Speisekartoffeln festkochend 2,5kg':
      _Rule('speisekartoffeln festkochend|kartoffeln festkochend|festkochende speisekartoffeln', fresh: true),
  'Bio Kartoffeln 1,5kg':
      _Rule('kartoffeln|speisekartoffeln|kartoffeln festkochend|speisekartoffeln festkochend', fresh: true),
  'Zwiebeln gelb 1kg': _Rule('zwiebeln gelb|gelbe zwiebeln|speisezwiebeln|zwiebeln', fresh: true),
  'Rote Zwiebeln 500g': _Rule('rote zwiebeln|zwiebeln rot', fresh: true),
  'Möhren / Karotten 1kg': _Rule('möhren|karotten|speisemöhren|deutsche möhren', fresh: true),
  'Bio Möhren 1kg': _Rule('möhren|karotten|speisemöhren|deutsche möhren', fresh: true),
  'Paprika Dreierpack 500g':
      _Rule('paprika mix|paprika rot gelb grün|mixed peppers|fresh mixed peppers|paprika dreierpack', fresh: true),
  'Spitzpaprika rot 500g': _Rule('spitzpaprika rot|rote spitzpaprika|spitzpaprika', fresh: true),
  'Rucola 125g': _Rule('rucola|italienischer rucola|rucola salat', fresh: true),
  'Babyspinat 125g': _Rule('babyspinat', fresh: true),
  'Zucchini 1kg': _Rule('zucchini', fresh: true),
  'Auberginen 1kg': _Rule('auberginen|aubergine', fresh: true),
  'Brokkoli 500g': _Rule('brokkoli', fresh: true),
  'Champignons braun 400g': _Rule('champignons braun|braune champignons', fresh: true),
  'Champignons weiß 400g': _Rule('champignons weiß|weiße champignons', fresh: true),
  'Heidelbeeren 300g': _Rule('heidelbeeren|kulturheidelbeeren|blaubeeren', fresh: true),
  'Erdbeeren 500g': _Rule('erdbeeren', fresh: true),
  'Zitronen Netz 500g': _Rule('zitronen|zitronen netz', fresh: true),
  'Bio Zitronen 500g': _Rule('zitronen|zitronen netz', fresh: true),
  'Knoblauch 200g': _Rule('knoblauch', fresh: true),
  'Ingwer 250g': _Rule('ingwer', fresh: true),
  // Milch, Butter, Käse
  'Skyr Natur 500g': _Rule('skyr natur|skyr|skyr pur'),
  'Skyr Vanille 500g': _Rule('skyr vanille|skyr bourbon vanille'),
  'Frische Vollmilch 3,5% 1L': _Rule('frische vollmilch|vollmilch frisch|frische vollmilch länger haltbar', min: 3.4, max: 3.6),
  'H-Vollmilch 3,5% 1L': _Rule('h-vollmilch|haltbare vollmilch', min: 3.4, max: 3.6),
  'Frische fettarme Milch 1,5% 1L': _Rule('frische fettarme milch|frische milch fettarm', min: 1.4, max: 1.6),
  'H-Milch fettarm 1,5% 1L':
      _Rule('fettarme h-milch|h-milch fettarm|haltbare fettarme milch|h-milch|haltbare milch', min: 1.4, max: 1.6, needsPercent: true),
  'Bio Frische Milch 3,8% 1L': _Rule('frische vollmilch|frische milch', min: 3.7, max: 3.9),
  'Bärenmarke Frische Alpenmilch 3,8% 1L': _Rule('frische alpenmilch', brands: ['barenmarke'], min: 3.7, max: 3.9),
  'Deutsche Markenbutter 250g': _Rule('deutsche markenbutter|markenbutter|butter|butter deutsche marken|butter deutsche marken butter|'
      'deutsche markenbutter mildgesäuert|süßrahmbutter|deutsche markenbutter süßrahm'),
  'Bio Süßrahmbutter 250g': _Rule('süßrahmbutter|butter|deutsche markenbutter|butter süßrahm'),
  'Kerrygold Irische Butter 250g': _Rule('irische butter|original irische butter', brands: ['kerrygold']),
  'Magerquark 500g': _magerquark,
  'Bio Magerquark 500g': _magerquark,
  'Speisequark 20% 500g': _Rule('speisequark|quark|speisequark halbfettstufe', min: 19, max: 21, needsPercent: true),
  'Naturjoghurt 3,5% 500g':
      _Rule('naturjoghurt|joghurt natur|joghurt mild|joghurt|naturjoghurt mild|joghurt mild natur', min: 3.4, max: 3.8, needsPercent: true),
  'Griechischer Joghurt 10% 500g': _Rule(
      'griechischer joghurt|joghurt griechischer art|joghurt nach griechischer art|joghurt nach griechischer art natur',
      min: 9, max: 10.5, needsPercent: true),
  'Schmand 24% 200g': _Rule('schmand', min: 20, max: 24.5),
  'Saure Sahne 10% 200g': _Rule('saure sahne', min: 9, max: 11),
  'Schlagsahne 30% 200g': _Rule('schlagsahne|sahne|frische schlagsahne', min: 30, max: 33),
  'Crème Fraîche 150g': _Rule('crème fraîche|crème fraîche natur'),
  'Gouda jung in Scheiben 400g':
      _Rule('gouda jung|gouda jung scheiben|käse gouda jung|junger gouda|junger gouda scheiben|gouda holland jung', min: 44),
  'Gouda mittelalt 300g': _Rule('gouda mittelalt|gouda mittelalt scheiben|mittelalter gouda', min: 44),
  'Butterkäse Scheiben 400g': _Rule('butterkäse|butterkäse scheiben|butterkäse mild|butterkäse mild scheiben'),
  'Emmentaler gerieben 200g': _Rule('emmentaler gerieben|geriebener emmentaler'),
  'Gouda gerieben 200g': _Rule('gouda gerieben|geriebener gouda|gouda jung gerieben', min: 44),
  'Mozzarella Kugel 125g': _mozzarella,
  'Bio Mozzarella 125g': _mozzarella,
  'Galbani Mozzarella 125g': _Rule('mozzarella|mozzarella classico', brands: ['galbani']),
  'Hirtenkäse / Weichkäse 250g': _Rule('hirtenkäse|hirtenkäse natur|hirtenkäse classic', min: 40, max: 50),
  'Original Griechischer Feta 200g': _Rule('feta|griechischer feta|original griechischer feta', min: 40, max: 50),
  'Frischkäse Doppelrahm 200g': _Rule('frischkäse doppelrahm|frischkäse doppelrahmstufe|frischkäse natur doppelrahmstufe'),
  'Philadelphia Original 175g': _Rule('original|natur|klassisch|klassisch doppelrahmstufe|frischkäse original', brands: ['philadelphia']),
  'Camembert 250g': _Rule('camembert|camembert mild cremig|camembert natur', min: 45, max: 60),
  'Parmigiano Reggiano 200g': _Rule('parmigiano reggiano|parmigiano reggiano dop'),
  'Frische Eier Bodenhaltung Gr. M/L 10er': _Rule('frische eier bodenhaltung|eier bodenhaltung', count: 10),
  'Freilandeier Gr. M/L 10er': _Rule('frische eier freilandhaltung|eier freilandhaltung|freilandeier|frische freilandeier', count: 10),
  'Bio Eier 10er': _Rule('eier|frische eier|deutsche eier|frische deutsche eier', count: 10),
  'Oatly Hafermilch Barista 1L':
      _Rule('barista edition hafer|barista edition|hafer barista|haferdrink barista|haferdrink barista edition', brands: ['oatly']),
  'Bio Haferdrink Natur 1L': _Rule('haferdrink|haferdrink natur|haferdrink naturell|haferdrink ohne zucker|haferdrink ungesüßt|'
      'haferdrink ohne zuckerzusatz|hafermilch|hafer drink ohne zucker'),
  'Bio Sojadrink Natur 1L':
      _Rule('sojadrink|sojadrink natur|sojadrink ungesüßt|sojadrink ohne zucker|soja drink ungesüßt|sojamilch'),
  'Müller Milchreis Zimt 200g': _Rule('milchreis zimt|milchreis original zimt', brands: ['muller', 'molkereialoismuller']),
  'Zott Sahnejoghurt Erdbeer 150g': _Rule('sahnejoghurt erdbeere|sahnejoghurt erdbeer|sahne joghurt erdbeere', brands: ['zott']),
  'Activia Natur 4x115g': _Rule('natur|joghurt natur', brands: ['activia']),
  // Brot, Müsli, Backen
  'Butter Toastbrot 500g': _Rule('buttertoast|butter toastbrot|buttertoastbrot'),
  'Vollkorn Toastbrot 500g': _Rule('vollkorntoast|vollkorn toastbrot'),
  'Golden Toast Butter 500g': _Rule('butter|buttertoast', brands: ['goldentoast']),
  'Weizenmischbrot geschnitten 500g': _Rule('weizenmischbrot|weizenmischbrot geschnitten'),
  'Vollkornbrot geschnitten 500g': _Rule('vollkornbrot|vollkornbrot geschnitten'),
  'Sonnenblumenkernbrot 500g': _Rule('sonnenblumenkernbrot|sonnenblumenbrot|sonnenblumenkernbrot geschnitten'),
  'Kräuterbutter Baguette 175g': _Rule('kräuterbutter baguette|kräuterbaguette'),
  'Knäckebrot Roggen 250g': _Rule('knäckebrot roggen|roggen knäckebrot|roggenknäcke'),
  'Wasa Knäckebrot Sesam 200g': _Rule('knäckebrot sesam|sesam', brands: ['wasa']),
  'Tortilla Wraps Weizen 6er 370g': _Rule('tortilla wraps|tortilla wraps weizen|weizen wraps|weizentortilla wraps|wraps'),
  'Pizzaboden mit Tomatensauce 600g': _Rule('pizzateig tomatensauce|pizzaboden tomatensauce|frischer pizzateig tomatensauce'),
  'Haferflocken zart 500g': _Rule('haferflocken zart|zarte haferflocken|haferflocken extra zart|haferflocken feinblatt'),
  'Haferflocken kernig 500g': _Rule('haferflocken kernig|kernige haferflocken|haferflocken großblatt'),
  'Bio Haferflocken 500g': _Rule('haferflocken|haferflocken zart|zarte haferflocken|haferflocken kernig|kernige haferflocken|'
      'haferflocken feinblatt|haferflocken großblatt'),
  'Kölln Flocken Blütenzart 500g': _Rule('blütenzarte haferflocken|flocken blütenzart|blütenzarte flocken|haferflocken blütenzart',
      brands: ['kolln', 'peterkollngmbhcokgaa']),
  'Weizenmehl Type 405 1kg': _Rule('weizenmehl|mehl', flour: 405),
  'Bio Dinkelmehl Type 630 1kg': _Rule('dinkelmehl|dinkelmehl hell', flour: 630),
  'Weißer Haushaltszucker 1kg':
      _Rule('zucker|raffinade zucker|haushaltszucker|weißer zucker|feinzucker|raffinade|kristallzucker|feiner zucker'),
  'Puderzucker 250g': _Rule('puderzucker'),
  'Frische Backhefe 42g': _Rule('frische backhefe|backhefe|frischhefe|frische hefe|hefe'),
  'Cornflakes 500g': _Rule('cornflakes'),
  'Früchtemüsli 1kg': _Rule('früchtemüsli|müsli früchte'),
  'Schokomüsli 750g': _Rule('schokomüsli|müsli schoko'),
  // Fleisch, Fisch, Veggie
  'Hackfleisch gemischt (Rind & Schwein) 500g': _Rule(
      'hackfleisch gemischt|gemischtes hackfleisch|hackfleisch gemischt rind schwein|gemischtes hackfleisch rind schwein'),
  'Rinderhackfleisch 500g': _Rule('rinderhackfleisch|rinderhack|hackfleisch rind|frisches rinderhackfleisch'),
  'Bio Rinderhackfleisch 400g': _Rule('rinderhackfleisch|rinderhack|hackfleisch rind'),
  'Hähnchenbrustfilet 600g': _Rule('hähnchenbrustfilet|hähnchenbrustfilets|frisches hähnchenbrustfilet'),
  'Hähnchen-Innenfilet 400g': _Rule('hähnchen innenfilet|hähnchen innenfilets'),
  'Wiener Würstchen 400g': _Rule('wiener würstchen|wiener'),
  'Kochschinken geschnitten 150g': _Rule('kochschinken|kochschinken geschnitten|kochschinken scheiben|delikatess kochschinken'),
  'Salami 1A 200g': _Rule('salami|salami 1a|salami klassisch'),
  'Lachsschinken 100g': _Rule('lachsschinken|delikatess lachsschinken'),
  'Bacon / Frühstücksspeck 100g': _Rule('bacon|frühstücksspeck|bacon frühstücksspeck|delikatess bacon'),
  'Schinkenwürfel 2x125g': _Rule('schinkenwürfel'),
  'Lachsfilet frisch mit Haut 300g': _Rule('lachsfilet frisch haut|frisches lachsfilet haut|frisches lachsfilet'),
  'Räucherlachs 200g': _Rule('räucherlachs|norwegischer räucherlachs|räucherlachs scheiben'),
  'Thunfisch in eigenem Saft 185g':
      _Rule('thunfisch eigenem saft|thunfisch eigenen saft|thunfischfilets eigenem saft|thunfischstücke eigenem saft'),
  'Thunfisch in Sonnenblumenöl 185g': _Rule('thunfisch sonnenblumenöl|thunfischfilets sonnenblumenöl|thunfischstücke sonnenblumenöl'),
  'Iglo Fischstäbchen 15er 450g': _Rule('fischstäbchen', brands: ['iglo']),
  'Fischstäbchen 15er 450g': _Rule('fischstäbchen'),
  'Tofu Natur Bio 400g': _Rule('tofu natur|tofu|tofu naturell'),
  'Räuchertofu Bio 350g': _Rule('räuchertofu|tofu geräuchert|geräucherter tofu'),
  'Veganes Hack 250g': _Rule('veganes hack|vegan hack|veganes hackfleisch'),
  'Falafel Bällchen 200g': _Rule('falafel bällchen|falafel|falafel balls'),
  'Hummus Natur 200g': _Rule('hummus natur|hummus|hummus classic|hummus klassisch'),
  // Nudeln, Reis, Konserven
  'Spaghetti No. 5 500g': _Rule('spaghetti'),
  'Penne Rigate 500g': _Rule('penne rigate|penne'),
  'Fusilli 500g': _Rule('fusilli|fusilli pasta|fusilli nudeln'),
  'Bio Vollkorn Spaghetti 500g': _Rule('vollkorn spaghetti'),
  'Barilla Spaghetti No. 5 500g': _Rule('spaghetti|spaghetti n5|pasta spaghetti', brands: ['barilla']),
  'Barilla Penne Rigate 500g': _Rule('penne rigate|pasta penne rigate', brands: ['barilla']),
  'Basmati Reis 1kg': _Rule('basmati reis'),
  'Jasmin Duftreis 1kg': _Rule('jasmin reis|jasmin duftreis|duftreis'),
  'Parboiled Spitzenlangkornreis 1kg': _Rule(
      'parboiled reis|spitzenlangkornreis|parboiled langkornreis|parboiled spitzenlangkornreis|spitzen langkorn reis parboiled'),
  'Passierte Tomaten 500g': _Rule('passierte tomaten|tomaten passiert'),
  'Gehackte Tomaten Dose 400g': _Rule('gehackte tomaten|tomaten gehackt|stückige tomaten|tomaten stückig|tomaten in stücken'),
  'Mutti Polpa stückige Tomaten 400g':
      _Rule('polpa|polpa stückige tomaten|feinstes tomatenfruchtfleisch|tomatenfruchtfleisch', brands: ['mutti']),
  'Tomatenmark dreifach konzentriert 200g': _Rule('tomatenmark|tomatenmark dreifach konzentriert|tomatenmark 3-fach konzentriert'),
  'Pesto Genovese grün 190g': _Rule('pesto genovese|pesto genovese grün|pesto verde|grünes pesto|pesto basilico'),
  'Pesto Rosso rot 190g': _Rule('pesto rosso|pesto rosso rot|rotes pesto'),
  'Barilla Pesto Alla Genovese 190g': _Rule('pesto genovese|pesto genovese basilikum', brands: ['barilla']),
  'Kidneybohnen Dose 400g': _Rule('kidneybohnen|rote kidneybohnen'),
  'Kichererbsen Dose 400g': _Rule('kichererbsen'),
  'Mais süß Dose 330g': _Rule('mais|gemüsemais|zuckermais|goldmais|mais süß'),
  'Grüne Erbsen mit Möhren 400g': _Rule('erbsen möhren|junge erbsen möhren|grüne erbsen möhren|sehr feine erbsen möhren'),
  'Natives Olivenöl Extra 750ml': _oliveOil,
  'Bio Olivenöl Extra 500ml': _oliveOil,
  'Rapsöl raffiniert 1L': _Rule('rapsöl|reines rapsöl|rapsöl raffiniert|raffiniertes rapsöl'),
  'Sonnenblumenöl 1L': _Rule('sonnenblumenöl|reines sonnenblumenöl|sonnenblumenöl raffiniert'),
  'Balsamico Essig di Modena 500ml': _Rule('aceto balsamico di modena|balsamico essig di modena|aceto balsamico|balsamico essig'),
  'Apfelessig 750ml': _Rule('apfelessig'),
  'Jodsalz mit Fluorid 500g': _Rule('jodsalz fluorid|jodsalz fluor|jodsalz fluorid rieselfähig'),
  'Schwarzer Pfeffer gemahlen 50g': _Rule('schwarzer pfeffer gemahlen|pfeffer schwarz gemahlen'),
  'Paprikapulver edelsüß 50g': _Rule('paprikapulver edelsüß|paprika edelsüß|paprika edelsüß gemahlen'),
  'Mittelscharfer Senf 200ml': _Rule('mittelscharfer senf|senf mittelscharf|delikatess senf mittelscharf|mittelscharfer delikatess senf'),
  'Bautz’ner Senf mittelscharf 200ml': _Rule('senf mittelscharf|mittelscharfer senf', brands: ['bautzner']),
  'Tomaten Ketchup 500ml': _Rule('tomatenketchup|ketchup|tomato ketchup'),
  'Heinz Tomato Ketchup 500ml': _Rule('tomato ketchup|tomatenketchup|ketchup', brands: ['heinz']),
  'Delikatess Mayonnaise 500ml': _Rule('delikatess mayonnaise|mayonnaise'),
  'Miracel Whip Original 500ml': _Rule('original|', brands: ['miracelwhip']),
  // Süßes und Salziges
  'Blütenhonig flüssig 500g': _Rule('blütenhonig flüssig|flüssiger blütenhonig'),
  'Erdbeerkonfitüre Extra 450g': _Rule('erdbeerkonfitüre extra|konfitüre extra erdbeere|erdbeerkonfitüre|konfitüre erdbeere|'
      'erdbeer konfitüre extra|marmelade erdbeere|erdbeermarmelade'),
  'Nutella Nuss-Nougat-Creme 450g': _Rule('|nuss nougat creme', brands: ['nutella']),
  'Nuss-Nougat-Creme 400g': _Rule('nuss nougat creme'),
  'Erdnussbutter Creamy 350g': _Rule('erdnussbutter creamy|erdnusscreme creamy|erdnuss creme creamy|peanut butter creamy|'
      'american style erdnusscreme creamy|erdnussbutter cremig'),
  'Dr. Oetker Ristorante Pizza Salame 320g':
      _Rule('ristorante pizza salame|ristorante salame|pizza ristorante salame', brands: ['droetker']),
  'Vollmilchschokolade 100g': _Rule('vollmilchschokolade|alpenvollmilch schokolade|alpenvollmilch|alpenmilch schokolade|'
      'schokolade vollmilch|vollmilch|alpenmilch'),
  'Zartbitterschokolade 70% 100g':
      _Rule('zartbitterschokolade|zartbitter|edelbitter schokolade|edelbitter|feine bitter', min: 68, max: 72, needsPercent: true),
  'Milka Alpenmilch Schokolade 100g': _Rule('alpenmilch|alpenmilch schokolade', brands: ['milka']),
  'Ritter Sport Alpenmilch 100g': _Rule('alpenmilch|alpenmilch schokolade', brands: ['rittersport']),
  'Haribo Goldbären 175g': _Rule('goldbären', brands: ['haribo']),
  'Kartoffelchips Paprika 200g': _Rule('kartoffelchips paprika|chips paprika|chips paprika style|chips kartoffelchips paprika'),
  'Kartoffelchips Gesalzen 200g': _Rule('kartoffelchips gesalzen|chips gesalzen|gesalzene kartoffelchips|chips gesalzen kartoffelchips'),
  'Funny-Frisch Chipsfrisch ungarisch 150g': _Rule('chipsfrisch ungarisch', brands: ['funnyfrisch']),
  'Pringles Original 185g': _Rule('original', brands: ['pringles']),
  'Erdnussflips 200g': _Rule('erdnussflips'),
  'Erdnüsse geröstet & gesalzen 200g': _Rule('erdnüsse geröstet gesalzen|geröstete erdnüsse gesalzen'),
  'Studentenfutter 200g': _Rule('studentenfutter|studentenfutter klassik|studentenfutter klassisch|studenten futter'),
  'Mandeln naturbelassen 200g': _Rule(
      'mandeln naturbelassen|mandeln natur|mandeln|ganze mandeln|mandeln ganz|mandelkerne|mandeln ganze kerne|kalifornische mandeln'),
  'Cashewkerne geröstet & gesalzen 150g':
      _Rule('cashewkerne geröstet gesalzen|cashews geröstet gesalzen|cashewnüsse geröstet gesalzen'),
  'Butterkeks 400g': _Rule('butterkeks|butterkekse|butterkekse doppelpack'),
  'Leibniz Butterkeks 200g': _Rule('butterkeks|original butterkeks', brands: ['leibniz', 'bahlsen']),
  'Doppelkeks mit Kakaocreme 500g':
      _Rule('doppelkeks|doppelkekse|doppelkeks kakaocreme|doppelkekse kakaocreme|doppelkeks kakaocremefüllung'),
  'Prinzen Rolle Schoko 400g': _Rule('prinzenrolle|prinzenrolle schoko|prinzen rolle kakao', brands: ['debeukelaer']),
  'Knoppers 8er 200g': _Rule('|milch haselnuss schnitte', brands: ['knoppers']),
  'Hanuta 10er 220g': _Rule('|haselnuss schnitten', brands: ['hanuta']),
  'Duplo 10er 182g': _Rule('|riegel', brands: ['duplo']),
  'Kinder Riegel 10er 210g': _Rule('riegel', brands: ['kinder']),
  'M&Ms Peanut 220g': _Rule('peanut', brands: ['mms']),
  // Getränke
  'Mineralwasser Medium 1,5L': _Rule('mineralwasser medium|natürliches mineralwasser medium|mineralwasser wenig kohlensäure'),
  'Mineralwasser Still 1,5L': _Rule('mineralwasser still|natürliches mineralwasser still|mineralwasser ohne kohlensäure|stilles mineralwasser'),
  'Mineralwasser Classic mit Sprudel 1,5L':
      _Rule('mineralwasser classic|natürliches mineralwasser classic|mineralwasser classic sprudel|mineralwasser spritzig'),
  'Gerolsteiner Medium 1L': _Rule('medium|mineralwasser medium', brands: ['gerolsteiner']),
  'Volvic Natürliches Mineralwasser 1,5L':
      _Rule('|natürliches mineralwasser|naturelle|mineralwasser naturelle', brands: ['volvic']),
  'Apfelsaft naturtrüb 100% 1L': _Rule('apfelsaft naturtrüb|naturtrüber apfelsaft|apfelsaft direktsaft naturtrüb|apfel direktsaft naturtrüb'),
  'Orangensaft 100% Direktsaft 1L': _Rule('orangensaft direktsaft|direktsaft orange'),
  'Hohes C Orange 1L': _Rule('orange|orangensaft', brands: ['hohesc']),
  'Multivitaminsaft 1,5L': _Rule('multivitaminsaft|multivitamin mehrfruchtsaft'),
  'Cola 1,5L': _Rule('cola|cola classic|cola original'),
  'Cola Zero 1,5L': _Rule('cola zero|cola zero zucker|cola zero sugar|cola zuckerfrei|cola ohne zucker'),
  'Coca-Cola Original 1,5L': _Rule('|original|classic|original taste', brands: ['cocacola']),
  'Coca-Cola Zero Sugar 1,5L': _Rule('zero|zero sugar|zero zucker', brands: ['cocacola']),
  'Fanta Orange 1,5L': _Rule('|orange', brands: ['fanta']),
  'Sprite 1,5L': _Rule('|original', brands: ['sprite']),
  'Eistee Pfirsich 1,5L': _Rule('eistee pfirsich|ice tea pfirsich|iced tea peach|ice tea peach'),
  'Eistee Zitrone 1,5L': _Rule('eistee zitrone|ice tea zitrone|iced tea lemon|ice tea lemon'),
  'Energy Drink Original 250ml': _Rule('energy drink|energy drink original|energy drink classic'),
  'Red Bull Energy Drink 250ml': _Rule('|energy drink|original|classic', brands: ['redbull']),
  'Kaffee Ganze Bohnen Crema 1kg': _Rule('caffè crema|caffè crema ganze bohnen|kaffee ganze bohnen crema|kaffeebohnen crema|'
      'caffè crema bohnen|café crema ganze bohnen'),
  'Lavazza Caffè Crema Bohnen 1kg':
      _Rule('caffè crema|caffè crema bohnen|caffè crema classico|caffè crema ganze bohnen', brands: ['lavazza']),
  'Filterkaffee gemahlen Röstfein 500g':
      _Rule('filterkaffee|filterkaffee gemahlen|röstkaffee gemahlen|gemahlener röstkaffee|kaffee gemahlen'),
  'Jacobs Krönung gemahlen 500g': _Rule('krönung|kaffee krönung|krönung gemahlen|krönung klassisch|filterkaffee krönung|krönung klassisch gemahlen',
      brands: ['jacobs']),
  'Tchibo Feine Milde gemahlen 500g': _Rule('feine milde|feine milde gemahlen|kaffee feine milde', brands: ['tchibo']),
  'Pilsener Bier 0,5L Dose': _Rule('pilsener|pils|pilsener bier|premium pils|pilsner', min: 4),
  'Krombacher Pils 0,5L Flasche': _Rule('pils|pilsener', brands: ['krombacher'], min: 4),
  'Bitburger Premium Pils 0,5L Flasche': _Rule('premium pils|pils|premium pilsener', brands: ['bitburger'], min: 4),
  // Haushalt und Drogerie
  'Geschirrspülmittel Ultra 500ml': _Rule('geschirrspülmittel ultra|spülmittel ultra|geschirrspülmittel|spülmittel'),
  'Pril Original Spülmittel 675ml': _Rule('original|original spülmittel', brands: ['pril']),
  'Klarspüler Spülmaschine 1L': _Rule('klarspüler|klarspüler spülmaschine'),
  'Spezialsalz Spülmaschine 2kg': _Rule('spezialsalz|regeneriersalz|spülmaschinensalz|spezialsalz spülmaschine'),
  'Allzweckreiniger Frischeduft 1L': _Rule('allzweckreiniger|allzweckreiniger frischeduft'),
  'Badreiniger Spray 750ml': _Rule('badreiniger|badreiniger spray'),
  'WC-Reinigungsgel 750ml': _Rule('wc reinigungsgel|wc reiniger gel|wc gel'),
  'Zahnpasta Kräuter 125ml': _Rule('zahnpasta kräuter|kräuter zahnpasta|zahncreme kräuter|kräuter zahncreme'),
  'Colgate Total Original 75ml': _Rule('total original|zahnpasta total original', brands: ['colgate']),
  'Nivea Pflegedusche Creme Soft 250ml': _Rule('creme soft|pflegedusche creme soft|duschgel creme soft', brands: ['nivea']),
  'Flüssigseife Nachfüllbeutel 1L': _Rule('flüssigseife nachfüllbeutel|flüssigseife nachfüllpack'),
};

/// Namen aller Regeln (Test: jede muss zu einem Katalogprodukt gehören).
Iterable<String> get ruleNames => _rules.keys;

class _Entry {
  final Product product;
  final _Rule rule;

  /// Eigenmarken-Produkt (sonst Markenprodukt).
  final bool own;
  final ({double amount, String base})? size;
  final Set<String> keys;

  factory _Entry(Product p) {
    var r = _rules[p.name];
    final own = r == null ? p.isPrivateLabel : r.brands.isEmpty;
    if (r == null) {
      final brand = _compact(p.brand ?? '');
      // Markenprodukt ohne Regel: Marke aus dem Katalognamen nehmen
      final name = own || p.brand == null ? p.name : p.name.replaceFirst(p.brand!, ' ');
      r = _Rule(name, brands: own || brand.isEmpty ? const [] : [brand]);
    }
    return _Entry._(p, r, own, {
      for (final n in r.names.split('|')) ..._keys(_words(n).where((w) => w != 'bio').toList()),
    });
  }

  _Entry._(this.product, this.rule, this.own, this.keys)
      : size = parseQuantity('${product.quantityAmount} ${product.quantityUnit}');

  bool accepts(_Row r) {
    if (rule.count != null ? r.count != rule.count : !_sameSize(size, r.size)) return false;
    if (product.isBio != r.bio) return false;
    if (rule.flour != null && r.flourType != rule.flour) return false;
    final pc = r.percent;
    if (pc == null) {
      if (rule.needsPercent) return false;
    } else if ((rule.min != null && pc < rule.min!) || (rule.max != null && pc > rule.max!)) {
      return false;
    }
    if (rule.fresh) {
      if (r.brands.any(_notFresh.contains)) return false;
      return r.ownKeys.any(keys.contains) || r.rawKeys.any(keys.contains);
    }
    if (own) return r.own && r.ownKeys.any(keys.contains);
    for (final b in rule.brands) {
      if (!r.nameCompact.contains(b) && !r.brands.any((x) => x.contains(b))) continue;
      if (r.keysWithout(b).any(keys.contains)) return true;
    }
    return false;
  }
}

List<_Entry> _entries = const [];
List<Product>? _entriesFor;

List<_Entry> _compiled() {
  final products = CatalogService.products;
  if (!identical(products, _entriesFor)) {
    _entriesFor = products;
    _entries = [for (final p in products) _Entry(p)];
  }
  return _entries;
}
