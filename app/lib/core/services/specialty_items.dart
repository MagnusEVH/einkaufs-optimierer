// app/lib/core/services/specialty_items.dart
//
// „Wo gibt es X?“, Teil „vermutlich“: Artikel, die man eher in Asia-,
// internationalen oder Bioläden findet, mit ihrer Küche. Für diese Läden gibt
// es keine Sortiments- oder Preisdaten; die Küche sagt nur, welcher Ladentyp
// den Artikel vermutlich führt. Ehrlich so angezeigt („vermutlich“).
//
// Selbst zusammengestellt. Fehlt etwas: eine Zeile ergänzen. Alltagsartikel
// (Milch, Reis, Tofu …) stehen in grundartikel.dart, nicht hier.

import 'package:flutter/foundation.dart';

import '../models/store.dart';

/// Küche eines Artikels und welche Läden sie führen.
enum Kueche {
  asiatisch('asiatisch', {SupermarketChain.asia}, null),
  indisch('indisch', {SupermarketChain.asia, SupermarketChain.international}, r'indi|indisch|desi|bharat|spice|masala'),
  tuerkisch('türkisch/orientalisch', {SupermarketChain.international},
      r'türk|turk|orient|arab|halal|persisch|bazaar|basar|anatol|istanbul|ankara|izmir|libanon|syri|marokk'),
  osteuropaeisch('osteuropäisch', {SupermarketChain.international},
      r'pols|sklep|russ|mix ?markt|kaukas|ukrain|русск|kalinka|rossij|baltik|litau|lett|rumän|bulgar'),
  afrikanisch('afrikanisch', {SupermarketChain.international, SupermarketChain.asia}, r'afro|afrika|african|ghana|nigeria|äthiop|eritre'),
  balkan('Balkan/griechisch', {SupermarketChain.international}, r'balkan|griech|kroat|serb|bosn|jugo|ex-yu|alban|mazedon'),
  lateinamerika('lateinamerikanisch', {SupermarketChain.international}, r'latin|mexi|brasil|peru|kolumb|venez'),
  bio('Bioladen', {SupermarketChain.bio}, null);

  const Kueche(this.label, this.chains, this._hint);

  final String label;

  /// Ladentypen, die diese Küche vermutlich führen.
  final Set<SupermarketChain> chains;
  final String? _hint;

  /// Gibt es typische Ladennamen für diese Küche?
  bool get hasNameHint => _hint != null;

  /// Passt der Ladenname besonders gut (z. B. „Polski Sklep“ für osteuropäisch)?
  bool nameFits(String storeName) {
    final h = _hint;
    return h != null && RegExp(h, caseSensitive: false).hasMatch(storeName);
  }

  /// Führt dieser Laden die Küche vermutlich?
  bool sells(Store s) => chains.contains(s.chain);
}

@immutable
class SpecialtyItem {
  final String name;
  final String icon;
  final Kueche kueche;
  final List<String> synonyms;
  const SpecialtyItem(this.name, this.icon, this.kueche, [this.synonyms = const []]);

  static const _a = Kueche.asiatisch;
  static const _i = Kueche.indisch;
  static const _t = Kueche.tuerkisch;
  static const _o = Kueche.osteuropaeisch;
  static const _f = Kueche.afrikanisch;
  static const _b = Kueche.balkan;
  static const _l = Kueche.lateinamerika;
  static const _bio = Kueche.bio;

  static const all = <SpecialtyItem>[
    // ── Asiatisch ─────────────────────────────────────────────────────────
    SpecialtyItem('Kimchi', '🥬', _a),
    SpecialtyItem('Reispapier', '🫓', _a, ['reisblätter', 'frühlingsrollenblätter']),
    SpecialtyItem('Miso', '🥣', _a, ['misopaste', 'miso paste', 'misosuppe']),
    SpecialtyItem('Nori', '🍙', _a, ['noriblätter', 'sushi algen', 'seetang', 'algen']),
    SpecialtyItem('Sushireis', '🍣', _a, ['sushi reis', 'klebreis', 'mochireis']),
    SpecialtyItem('Wasabi', '🟢', _a),
    SpecialtyItem('Fischsauce', '🐟', _a, ['fischsoße', 'nuoc mam', 'nam pla']),
    SpecialtyItem('Austernsauce', '🦪', _a, ['austernsoße']),
    SpecialtyItem('Hoisinsauce', '🍶', _a, ['hoisin', 'hoisinsoße']),
    SpecialtyItem('Gochujang', '🌶️', _a, ['koreanische chilipaste']),
    SpecialtyItem('Sambal Oelek', '🌶️', _a, ['sambal']),
    SpecialtyItem('Currypaste', '🍛', _a, ['rote currypaste', 'grüne currypaste', 'thai curry paste']),
    SpecialtyItem('Reisnudeln', '🍜', _a, ['pho nudeln', 'reisbandnudeln']),
    SpecialtyItem('Glasnudeln', '🍜', _a),
    SpecialtyItem('Udon', '🍜', _a, ['udonnudeln', 'udon nudeln']),
    SpecialtyItem('Soba', '🍜', _a, ['sobanudeln', 'soba nudeln']),
    SpecialtyItem('Pak Choi', '🥬', _a, ['pak choy', 'bok choy']),
    SpecialtyItem('Zitronengras', '🌿', _a, ['lemongrass']),
    SpecialtyItem('Galgant', '🫚', _a),
    SpecialtyItem('Thai-Basilikum', '🌿', _a, ['thai basilikum', 'thaibasilikum']),
    SpecialtyItem('Kaffirlimettenblätter', '🍃', _a, ['kaffir limette', 'limettenblätter']),
    SpecialtyItem('Shiitake', '🍄', _a, ['shiitakepilze', 'mu-err', 'mu err', 'morcheln getrocknet']),
    SpecialtyItem('Panko', '🍞', _a, ['pankomehl']),
    SpecialtyItem('Tamarinde', '🟤', _a, ['tamarindenpaste']),
    SpecialtyItem('Dim Sum', '🥟', _a, ['dumplings', 'gyoza', 'jiaozi', 'baozi']),
    SpecialtyItem('Wan-Tan-Blätter', '🥟', _a, ['wantan', 'wonton', 'wontonblätter', 'frühlingsrollenteig']),
    SpecialtyItem('Mochi', '🍡', _a),
    SpecialtyItem('Matcha', '🍵', _a, ['matchapulver']),
    SpecialtyItem('Tapiokaperlen', '🧋', _a, ['tapioka', 'bubble tea perlen', 'bubble tea']),
    SpecialtyItem('Sojabohnenpaste', '🫘', _a, ['doenjang', 'bohnenpaste']),
    SpecialtyItem('Sesampaste', '🥜', _a, ['chinesische sesampaste']),
    SpecialtyItem('Chiliöl', '🌶️', _a, ['chili crisp', 'lao gan ma']),
    SpecialtyItem('Instant-Ramen', '🍜', _a, ['shin ramyun', 'buldak', 'samyang', 'nissin']),
    // ── Indisch ───────────────────────────────────────────────────────────
    SpecialtyItem('Ghee', '🧈', _i, ['butterschmalz indisch']),
    SpecialtyItem('Paneer', '🧀', _i),
    SpecialtyItem('Garam Masala', '🧂', _i, ['masala', 'chaat masala', 'tandoori masala']),
    SpecialtyItem('Naan', '🫓', _i, ['naanbrot', 'chapati', 'roti']),
    SpecialtyItem('Atta', '🌾', _i, ['chapatimehl', 'chapati mehl']),
    SpecialtyItem('Dal', '🫘', _i, ['urad dal', 'moong dal', 'toor dal', 'chana dal']),
    SpecialtyItem('Papadam', '🫓', _i, ['poppadom', 'papad']),
    SpecialtyItem('Mango Chutney', '🥭', _i, ['chutney', 'mangochutney']),
    SpecialtyItem('Asafoetida', '🧂', _i, ['asant', 'hing']),
    // ── Türkisch / orientalisch ───────────────────────────────────────────
    SpecialtyItem('Sucuk', '🌭', _t, ['sucuk wurst', 'knoblauchwurst türkisch']),
    SpecialtyItem('Ayran', '🥛', _t),
    SpecialtyItem('Yufka', '🫓', _t, ['yufkateig', 'börek teig', 'filoteig', 'dürüm fladen']),
    SpecialtyItem('Simit', '🥯', _t),
    SpecialtyItem('Pide', '🫓', _t, ['türkisches fladenbrot', 'lahmacun']),
    SpecialtyItem('Baklava', '🍯', _t),
    SpecialtyItem('Lokum', '🍬', _t, ['turkish delight']),
    SpecialtyItem('Helva', '🍯', _t, ['halva', 'halwa', 'chalwa']),
    SpecialtyItem('Kaymak', '🥛', _t, ['kajmak']),
    SpecialtyItem('Sumach', '🧂', _t, ['sumac']),
    SpecialtyItem('Pul Biber', '🌶️', _t, ['chiliflocken türkisch', 'isot']),
    SpecialtyItem("Za'atar", '🌿', _t, ['zaatar', 'zatar']),
    SpecialtyItem('Granatapfelsirup', '🍷', _t, ['granatapfelmelasse', 'nar ekşisi', 'nar eksisi']),
    SpecialtyItem('Falafel', '🧆', _t, ['falafelmischung']),
    SpecialtyItem('Halloumi', '🧀', _t, ['hellim']),
    SpecialtyItem('Weinblätter', '🍃', _t, ['gefüllte weinblätter', 'dolma', 'sarma']),
    SpecialtyItem('Rosenwasser', '🌹', _t, ['orangenblütenwasser']),
    SpecialtyItem('Halal-Fleisch', '🥩', _t, ['halal', 'helal']),
    // ── Osteuropäisch ─────────────────────────────────────────────────────
    SpecialtyItem('Pelmeni', '🥟', _o),
    SpecialtyItem('Wareniki', '🥟', _o, ['pierogi', 'piroggen', 'vareniki']),
    SpecialtyItem('Kwass', '🍺', _o, ['kvass']),
    SpecialtyItem('Smetana', '🥛', _o, ['śmietana', 'smietana']),
    SpecialtyItem('Twarog', '🧀', _o, ['tworog', 'twaróg', 'quark russisch']),
    SpecialtyItem('Buchweizen', '🌾', _o, ['gretschka', 'grechka', 'kasza gryczana', 'kascha']),
    SpecialtyItem('Kabanos', '🌭', _o, ['kabanossi', 'kabanosy', 'kiełbasa', 'kielbasa']),
    SpecialtyItem('Salzgurken', '🥒', _o, ['ogórki kiszone', 'ogorki kiszone', 'russische gurken']),
    SpecialtyItem('Sprotten', '🐟', _o, ['sprotten in öl']),
    SpecialtyItem('Prjaniki', '🍪', _o, ['pierniki', 'russische lebkuchen']),
    SpecialtyItem('Ptasie Mleczko', '🍫', _o, ['vogelmilch']),
    SpecialtyItem('Żurek', '🍲', _o, ['zurek', 'barszcz', 'borschtsch', 'soljanka']),
    SpecialtyItem('Tschak-Tschak', '🍯', _o, ['chak-chak']),
    SpecialtyItem('Rjaschenka', '🥛', _o, ['ryazhenka', 'warenez']),
    // ── Afrikanisch ───────────────────────────────────────────────────────
    SpecialtyItem('Fufu', '🍠', _f, ['fufumehl', 'fufu mehl']),
    SpecialtyItem('Gari', '🍠', _f),
    SpecialtyItem('Maniok', '🍠', _f, ['cassava', 'yuca', 'maniokmehl']),
    SpecialtyItem('Kochbananen', '🍌', _f, ['plantains', 'kochbanane', 'plantain']),
    SpecialtyItem('Yams', '🍠', _f, ['yamswurzel']),
    SpecialtyItem('Palmöl', '🫗', _f, ['rotes palmöl']),
    SpecialtyItem('Egusi', '🌰', _f),
    SpecialtyItem('Teff', '🌾', _f, ['injera', 'teffmehl']),
    // ── Balkan / griechisch ───────────────────────────────────────────────
    SpecialtyItem('Ajvar', '🫑', _b),
    SpecialtyItem('Pindjur', '🫑', _b, ['ljutenica', 'lutenica']),
    SpecialtyItem('Taramas', '🐟', _b, ['tarama', 'taramosalata']),
    SpecialtyItem('Burek', '🥧', _b, ['börek', 'pita bosnisch']),
    // ── Lateinamerikanisch ────────────────────────────────────────────────
    SpecialtyItem('Masa Harina', '🌽', _l, ['maismehl für tortillas', 'harina pan', 'arepa mehl']),
    SpecialtyItem('Dulce de Leche', '🍮', _l),
    SpecialtyItem('Yerba Mate', '🧉', _l, ['mate tee', 'mate']),
    SpecialtyItem('Chipotle', '🌶️', _l, ['chipotle in adobo']),
    // ── Bioladen ──────────────────────────────────────────────────────────
    SpecialtyItem('Tempeh', '🫘', _bio),
    SpecialtyItem('Lupinen', '🫘', _bio, ['lupinenmehl', 'lupinenkaffee']),
    SpecialtyItem('Hefeflocken', '🧂', _bio, ['edelhefeflocken']),
    SpecialtyItem('Mandelmus', '🥜', _bio, ['cashewmus', 'nussmus', 'haselnussmus']),
    SpecialtyItem('Kokosblütenzucker', '🥥', _bio, ['kokosblütensirup']),
    SpecialtyItem('Dinkelreis', '🌾', _bio, ['grünkern', 'emmer', 'einkorn']),
    SpecialtyItem('Amaranth', '🌾', _bio, ['gepuffter amaranth']),
    SpecialtyItem('Erdmandeln', '🌰', _bio, ['erdmandel', 'tigernüsse']),
    SpecialtyItem('Seitan', '🌱', _bio, ['weizeneiweiß', 'glutenpulver']),
    SpecialtyItem('Sauerteig-Starter', '🍞', _bio, ['anstellgut', 'backferment']),
  ];

  // ── Erkennung ────────────────────────────────────────────────────────────

  static Map<String, SpecialtyItem>? _index;

  /// Klein, Umlaute vereinheitlicht (ae → ä), Satzzeichen weg.
  static String norm(String s) => s
      .toLowerCase()
      .replaceAll('ae', 'ä')
      .replaceAll('oe', 'ö')
      .replaceAll('ue', 'ü')
      .replaceAll(RegExp(r"[^\p{L}\p{N}'\- ]", unicode: true), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  /// Einfache Mehr- und Einzahl ("Kochbanane" ↔ "Kochbananen").
  static Iterable<String> _forms(String key) sync* {
    yield key;
    if (key.length < 4) return;
    yield '${key}n';
    yield '${key}s';
    yield '${key}e';
    if (key.endsWith('n') || key.endsWith('s') || key.endsWith('e')) yield key.substring(0, key.length - 1);
  }

  static Map<String, SpecialtyItem> get _byKey {
    final cached = _index;
    if (cached != null) return cached;
    final map = <String, SpecialtyItem>{};
    for (final a in all) {
      for (final k in [a.name, ...a.synonyms]) {
        map.putIfAbsent(norm(k), () => a);
      }
    }
    for (final a in all) {
      for (final k in [a.name, ...a.synonyms]) {
        for (final f in _forms(norm(k))) {
          map.putIfAbsent(f, () => a);
        }
      }
    }
    return _index = map;
  }

  /// Spezialartikel zu einer Eingabe, oder null. "Bio " davor zählt nicht.
  static SpecialtyItem? find(String text) {
    var t = norm(text);
    if (t.startsWith('bio ')) t = t.substring(4);
    if (t.length < 2) return null;
    return _byKey[t];
  }

  /// Vorschläge beim Tippen: Namen oder Synonyme, die mit der Eingabe beginnen, dann enthalten.
  static List<SpecialtyItem> search(String query, {int limit = 6}) {
    final q = norm(query);
    if (q.length < 2) return const [];
    final starts = <SpecialtyItem>[];
    final contains = <SpecialtyItem>[];
    for (final a in all) {
      final keys = [a.name, ...a.synonyms].map(norm);
      if (keys.any((k) => k.startsWith(q))) {
        starts.add(a);
      } else if (keys.any((k) => k.contains(q))) {
        contains.add(a);
      }
    }
    starts.sort((a, b) => a.name.length.compareTo(b.name.length));
    return [...starts, ...contains].take(limit).toList();
  }
}
