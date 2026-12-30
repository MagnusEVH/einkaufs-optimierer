// app/lib/core/services/item_icons.dart
//
// Icon und Warengruppe für jeden Listenartikel (Vorbild: Bring!).
// Reihenfolge der Regeln zählt: zusammengesetzte Wörter zuerst
// ("Kartoffelchips" ist Snack, nicht Gemüse; "Butterkeks" ist Keks).
// Icons sind eigene Bilder, `bild:<motiv-id>` (Quelle app/tool/icons/, Anzeige über `ItemIcon`).

import '../models/product.dart';
import 'grundartikel.dart';

class ItemCategory {
  final String id;
  final String name;
  final String icon;
  const ItemCategory(this.id, this.name, this.icon);
}

class ItemIcons {
  ItemIcons._();

  static const fallbackIcon = 'bild:gruppe-sonstiges';
  static const other = ItemCategory('sonstiges', 'Sonstiges', 'bild:gruppe-sonstiges');

  /// Warengruppen in der Reihenfolge eines typischen Wegs durch den Markt.
  /// Die IDs mit 1111… sind die des Preis-Katalogs (products_seed_250.json),
  /// die anderen gibt es nur für die Liste (siehe [Warengruppe]).
  static const categories = <ItemCategory>[
    ItemCategory(Warengruppe.obst, 'Obst & Gemüse', 'bild:gruppe-obst-gemuese'),
    ItemCategory(Warengruppe.brot, 'Brot & Backwaren', 'bild:gruppe-brot-backwaren'),
    ItemCategory(Warengruppe.molkerei, 'Molkerei & Eier', 'bild:gruppe-milch-kaese'),
    ItemCategory(Warengruppe.fleisch, 'Fleisch, Fisch & Veggie', 'bild:gruppe-fleisch-fisch-veggie'),
    ItemCategory(Warengruppe.tiefkuehl, 'Tiefkühl', 'bild:gruppe-tiefkuehl'),
    ItemCategory(Warengruppe.vorrat, 'Vorrat & Teigwaren', 'bild:gruppe-vorrat'),
    ItemCategory(Warengruppe.backen, 'Gewürze & Backen', 'bild:gruppe-gewuerze-backen'),
    ItemCategory(Warengruppe.suess, 'Süßes & Snacks', 'bild:gruppe-suesses-snacks'),
    ItemCategory(Warengruppe.getraenke, 'Getränke & Kaffee', 'bild:gruppe-getraenke'),
    ItemCategory(Warengruppe.drogerie, 'Drogerie & Haushalt', 'bild:gruppe-drogerie-haushalt'),
    ItemCategory(Warengruppe.baby, 'Baby', 'bild:gruppe-baby'),
    ItemCategory(Warengruppe.tier, 'Tierbedarf', 'bild:gruppe-tier'),
  ];

  static const _obst = '11111111-0000-0000-0000-000000000001';
  static const _molkerei = '11111111-0000-0000-0000-000000000002';
  static const _brot = '11111111-0000-0000-0000-000000000003';
  static const _fleisch = '11111111-0000-0000-0000-000000000004';
  static const _vorrat = '11111111-0000-0000-0000-000000000005';
  static const _suess = '11111111-0000-0000-0000-000000000006';
  static const _getraenke = '11111111-0000-0000-0000-000000000007';
  static const _drogerie = '11111111-0000-0000-0000-000000000008';

  /// (Wortanfänge oder Wortteile, Icon, Warengruppe). Erste passende Regel gewinnt.
  static const List<(List<String>, String, String)> _rules = [
    // Drogerie & Haushalt zuerst (enthält Wörter wie "salz", "milch", "mandel")
    (['klarspüler', 'klarspueler'], 'bild:klarspueler', _drogerie),
    (['spezialsalz', 'regeneriersalz'], 'bild:spezialsalz', _drogerie),
    (['spülmaschine', 'spuelmaschine', 'somat'], 'bild:spuelmaschinentabs', _drogerie),
    (['spülmittel', 'spuelmittel', 'pril', 'geschirr'], 'bild:spuelmittel', _drogerie),
    (['schwamm', 'schwämme'], 'bild:schwaemme', _drogerie),
    (['weichspüler', 'weichspueler'], 'bild:weichspueler', _drogerie),
    (['colorwaschmittel', 'feinwaschmittel'], 'bild:colorwaschmittel', _drogerie),
    (['waschmittel', 'ariel', 'persil'], 'bild:waschmittel', _drogerie),
    (['toilettenpapier', 'klopapier'], 'bild:toilettenpapier', _drogerie),
    (['küchenrolle', 'kuechenrolle'], 'bild:kuechenrolle', _drogerie),
    (['taschentüch', 'taschentuech', 'tempo'], 'bild:taschentuecher', _drogerie),
    (['zahnbürste', 'zahnbuerste'], 'bild:zahnbuerste', _drogerie),
    (['zahnpasta', 'zahncreme', 'colgate', 'elmex', 'zahnseide'], 'bild:zahnpasta', _drogerie),
    (['duschgel', 'pflegedusche'], 'bild:duschgel', _drogerie),
    (['shampoo', 'spülung'], 'bild:shampoo', _drogerie),
    (['seife'], 'bild:seife', _drogerie),
    (['deo'], 'bild:deo', _drogerie),
    (['creme soft', 'nivea', 'bodylotion'], 'bild:creme', _drogerie),
    (['wc-'], 'bild:wc-reiniger', _drogerie),
    (['glasreiniger', 'fensterreiniger'], 'bild:glasreiniger', _drogerie),
    (['badreiniger'], 'bild:badreiniger', _drogerie),
    (['bodenreiniger'], 'bild:bodenreiniger', _drogerie),
    (['reiniger', 'meister proper', 'putz'], 'bild:allzweckreiniger', _drogerie),
    (['müllbeutel', 'muellbeutel', 'müllsack'], 'bild:muellbeutel', _drogerie),
    (['backpapier'], 'bild:backpapier', _drogerie),
    (['gefrierbeutel'], 'bild:gefrierbeutel', _drogerie),
    (['alufolie', 'frischhaltefolie'], 'bild:alufolie', _drogerie),
    (['feuchttücher', 'feuchttuecher'], 'bild:feuchttuecher', _drogerie),
    (['windel'], 'bild:windeln', _drogerie),
    (['batterie'], 'bild:elektro', _drogerie),
    // Zusammengesetzte Lebensmittel vor ihren Bestandteilen
    (['chips', 'pringles', 'chipsfrisch'], 'bild:chips', _suess),
    (['pizzaboden'], 'bild:teigrolle', _brot),
    (['pizza', 'ristorante'], 'bild:pizza', _vorrat),
    (['müsli', 'muesli', 'cornflakes', 'granola'], 'bild:muesli', _vorrat),
    (['haferflocken', 'flocken'], 'bild:haferflocken', _brot),
    (['milchreis', 'pudding', 'grand dessert', 'dessert'], 'bild:pudding', _molkerei),
    (['gehackte tomaten'], 'bild:dosentomaten', _vorrat),
    (['tomatenmark'], 'bild:tomatenmark', _vorrat),
    (['passierte', 'polpa'], 'bild:passierte-tomaten', _vorrat),
    (['ketchup'], 'bild:ketchup', _vorrat),
    (['mayonnaise', 'miracel', 'remoulade'], 'bild:mayonnaise', _vorrat),
    (['senf'], 'bild:senf', _vorrat),
    (['konfitüre', 'marmelade', 'gelee'], 'bild:marmelade', _vorrat),
    (['nutella', 'nuss-nougat', 'nougat'], 'bild:nusscreme', _vorrat),
    (['erdnussbutter'], 'bild:nusscreme', _vorrat),
    (['erdnussflips', 'erdnüsse', 'erdnuss', 'flips'], 'bild:erdnuesse', _suess),
    (['schokolade', 'schoko', 'milka', 'ritter sport', 'kinder'], 'bild:schokolade', _suess),
    (['duplo', 'hanuta', 'knoppers'], 'bild:riegel', _suess),
    (['waffel'], 'bild:waffeln', _suess),
    (['keks', 'prinzen', 'leibniz', 'cookie'], 'bild:kekse', _suess),
    (['bonbon'], 'bild:bonbons', _suess),
    (['gummi', 'haribo', 'goldbären', 'm&m', 'lakritz'], 'bild:gummibaerchen', _suess),
    (['salzstangen', 'brezel', 'laugen'], 'bild:salzstangen', _suess),
    (['studentenfutter'], 'bild:nussmischung', _suess),
    (['mandel'], 'bild:mandeln', _suess),
    (['walnuss'], 'bild:walnuss', _suess),
    (['cashew', 'haselnuss', 'nüsse'], 'bild:nuesse', _suess),
    (['magnum'], 'bild:eis-am-stiel', _suess),
    ([' eis ', 'speiseeis'], 'bild:eis', _suess),
    (['wassermelone'], 'bild:wassermelone', _obst),
    (['fischstäbchen'], 'bild:fischstaebchen', _fleisch),
    (['thunfisch', 'hering'], 'bild:fischdose', _fleisch),
    (['lachsfilet', 'räucherlachs'], 'bild:lachs', _fleisch),
    (['garnele'], 'bild:garnelen', _fleisch),
    (['fisch'], 'bild:fisch', _fleisch),
    (['vegan', 'tofu', 'räuchertofu', 'seitan'], 'bild:veggie', _fleisch),
    (['falafel'], 'bild:falafel', _fleisch),
    (['hummus'], 'bild:feinkostsalat', _fleisch),
    (['schinken'], 'bild:schinken', _fleisch),
    (['bacon', 'speck'], 'bild:speck', _fleisch),
    (['salami'], 'bild:salami', _fleisch),
    (['mortadella', 'aufschnitt'], 'bild:aufschnitt', _fleisch),
    (['leberwurst', 'teewurst', 'mettwurst', 'streichwurst'], 'bild:streichwurst', _fleisch),
    (['wurst', 'würstchen', 'wiener'], 'bild:wuerstchen', _fleisch),
    (['hähnchenbrust', 'haehnchenbrust', 'hühnerbrust', 'putenbrust'], 'bild:haehnchenbrust', _fleisch),
    (['hähnchen', 'haehnchen', 'hühnchen', 'pute', 'geflügel', 'chicken'], 'bild:haehnchen', _fleisch),
    (['hackfleisch', 'hack ', 'rinderhack'], 'bild:hackfleisch', _fleisch),
    (['schnitzel'], 'bild:schnitzel', _fleisch),
    (['gulasch'], 'bild:gulasch', _fleisch),
    (['rind', 'schwein', 'steak', 'fleisch'], 'bild:steak', _fleisch),
    (['eistee', 'ice tea'], 'bild:limonade', _getraenke),
    (['orangensaft', 'hohes c'], 'bild:orangensaft', _getraenke),
    (['apfelsaft'], 'bild:apfelsaft', _getraenke),
    (['saft', 'schorle', 'nektar', 'smoothie'], 'bild:saft', _getraenke),
    ([' cola', '-cola', 'mezzo'], 'bild:cola', _getraenke),
    (['fanta', 'sprite', 'limo'], 'bild:limonade', _getraenke),
    (['energy', 'red bull'], 'bild:energydrink', _getraenke),
    (['wasser', 'gerolsteiner', 'volvic', 'sprudel'], 'bild:wasser', _getraenke),
    (['bier', 'pils', 'krombacher', 'bitburger', 'radler', 'weizen 0,5'], 'bild:bier', _getraenke),
    (['weißwein'], 'bild:weisswein', _getraenke),
    (['rosewein', 'roséwein'], 'bild:rosewein', _getraenke),
    (['sekt', 'prosecco'], 'bild:sekt', _getraenke),
    ([' wein', 'rotwein'], 'bild:wein', _getraenke),
    (['kaffeepads'], 'bild:kaffeepads', _getraenke),
    (['kaffeesahne', 'kaffeemilch', 'kondensmilch'], 'bild:sahne', _molkerei),
    (['kaffee', 'espresso', 'caffè', 'jacobs', 'tchibo', 'lavazza', 'cappuccino'], 'bild:kaffee', _getraenke),
    (['kamille', 'pfefferminz', 'kräutertee', 'früchtetee'], 'bild:kraeutertee', _getraenke),
    (['tee'], 'bild:tee', _getraenke),
    (['haferdrink', 'sojadrink', 'hafermilch', 'mandeldrink', 'oatly'], 'bild:pflanzenmilch', _molkerei),
    (['knäckebrot', 'knaeckebrot', 'wasa'], 'bild:knaeckebrot', _brot),
    (['baguette'], 'bild:baguette', _brot),
    (['croissant'], 'bild:croissant', _brot),
    (['brötchen', 'broetchen', 'semmel'], 'bild:broetchen', _brot),
    (['wrap', 'tortilla'], 'bild:fladen', _brot),
    (['toast'], 'bild:toast', _brot),
    (['brot'], 'bild:brotlaib', _brot),
    (['kuchen', 'torte'], 'bild:kuchen', _brot),
    (['philadelphia', 'frischkäse', 'frischkaese'], 'bild:frischkaese', _molkerei),
    (['mozzarella', 'feta'], 'bild:weisser-kaese', _molkerei),
    (['camembert'], 'bild:weichkaese', _molkerei),
    (['parmigiano', 'parmesan'], 'bild:reibekaese', _molkerei),
    (['käse', 'kaese', 'gouda', 'emmentaler'], 'bild:kaese', _molkerei),
    (['buttermilch'], 'bild:milchgetraenk', _molkerei),
    (['butter'], 'bild:butter', _molkerei),
    (['eier ', ' ei '], 'bild:eier', _molkerei),
    (['schmand', 'crème fraîche', 'creme fraiche', 'saure sahne'], 'bild:schmand', _molkerei),
    (['naturjoghurt', 'skyr', 'quark'], 'bild:naturjoghurt', _molkerei),
    (['joghurt', 'activia'], 'bild:joghurt', _molkerei),
    (['sahne'], 'bild:sahne', _molkerei),
    (['kefir', 'buttermilch'], 'bild:milchgetraenk', _molkerei),
    (['milch'], 'bild:milch', _molkerei),
    (['spaghetti', 'spagetti', 'capellini'], 'bild:spaghetti', _vorrat),
    (['tortellini', 'tortelloni'], 'bild:tortellini', _vorrat),
    (['ravioli'], 'bild:ravioli', _vorrat),
    (['maultasche'], 'bild:maultaschen', _vorrat),
    (['penne', 'rigatoni'], 'bild:penne', _vorrat),
    (['fusilli', 'spiralnudel', 'spirelli'], 'bild:fusilli', _vorrat),
    (['farfalle'], 'bild:farfalle', _vorrat),
    (['lasagne'], 'bild:lasagneplatten', _vorrat),
    (['makkaroni', 'maccheroni', 'hörnchennudel'], 'bild:makkaroni', _vorrat),
    (['spätzle', 'knöpfle'], 'bild:spaetzle', _vorrat),
    (['tagliatelle', 'bandnudel', 'pappardelle'], 'bild:tagliatelle', _vorrat),
    (['nudel', 'pasta'], 'bild:nudeln', _vorrat),
    (['reis'], 'bild:reis', _vorrat),
    (['dose', 'konserve'], 'bild:konserve', _vorrat),
    (['pesto'], 'bild:pesto', _vorrat),
    (['linsen'], 'bild:linsen', _vorrat),
    (['bohnen', 'kichererbsen'], 'bild:huelsenfruechte', _vorrat),
    (['mais'], 'bild:dose-mais', _vorrat),
    (['erbsen'], 'bild:erbsen', _vorrat),
    (['olivenöl'], 'bild:olivenoel', _vorrat),
    (['rapsöl', 'sonnenblumenöl', ' öl '], 'bild:oel', _vorrat),
    (['essig', 'balsamico'], 'bild:essig', _vorrat),
    (['paprikapulver'], 'bild:gewuerz-rot', _vorrat),
    (['salz'], 'bild:salz', _vorrat),
    (['pfeffer'], 'bild:pfeffer', _vorrat),
    (['zimt'], 'bild:zimt', _vorrat),
    (['gewürz'], 'bild:gewuerz', _vorrat),
    (['brühe', 'bruehe', 'fond'], 'bild:bruehe', _vorrat),
    (['suppe'], 'bild:suppe', _vorrat),
    (['honig'], 'bild:honig', _vorrat),
    (['mehl'], 'bild:mehl', _brot),
    (['zucker'], 'bild:zucker', _brot),
    (['backpulver'], 'bild:backpulver', _brot),
    (['hefe'], 'bild:hefe', _brot),
    (['stärke'], 'bild:mehl', _brot),
    // Obst & Gemüse zuletzt
    (['banane'], 'bild:banane', _obst),
    (['apfel', 'äpfel', 'aepfel'], 'bild:apfel', _obst),
    (['birne'], 'bild:birne', _obst),
    (['mandarine', 'clementine'], 'bild:mandarine', _obst),
    (['orange'], 'bild:orange', _obst),
    (['limette'], 'bild:limette', _obst),
    (['zitrone'], 'bild:zitrone', _obst),
    (['erdbeer'], 'bild:erdbeere', _obst),
    (['himbeer'], 'bild:himbeere', _obst),
    (['heidelbeer', 'blaubeer'], 'bild:heidelbeere', _obst),
    (['beeren'], 'bild:beeren', _obst),
    (['traube', 'weintraube'], 'bild:weintrauben', _obst),
    (['kiwi'], 'bild:kiwi', _obst),
    (['melone'], 'bild:honigmelone', _obst),
    (['ananas'], 'bild:ananas', _obst),
    (['mango'], 'bild:mango', _obst),
    (['avocado'], 'bild:avocado', _obst),
    (['gurke'], 'bild:gurke', _obst),
    (['zucchini'], 'bild:zucchini', _obst),
    (['tomate'], 'bild:tomate', _obst),
    (['kartoffel'], 'bild:kartoffel', _obst),
    (['zwiebel'], 'bild:zwiebel', _obst),
    (['knoblauch'], 'bild:knoblauch', _obst),
    (['ingwer'], 'bild:ingwer', _obst),
    (['möhre', 'moehre', 'karotte'], 'bild:moehre', _obst),
    (['paprika'], 'bild:paprika', _obst),
    (['brokkoli'], 'bild:brokkoli', _obst),
    (['blumenkohl'], 'bild:blumenkohl', _obst),
    (['kohl'], 'bild:kohl', _obst),
    (['aubergine'], 'bild:aubergine', _obst),
    (['champignon', 'pilz'], 'bild:pilze', _obst),
    (['spinat'], 'bild:spinat', _obst),
    (['lauch', 'porree'], 'bild:lauch', _obst),
    (['salat', 'rucola'], 'bild:salat', _obst),
    (['obst'], 'bild:gruppe-obst-gemuese', _obst),
    (['gemüse', 'gemuese'], 'bild:gemuese-mix', _obst),
  ];

  /// Marken, die sonst niemand erkennt. Anders als [_rules] nur als ganzes Wort:
  /// "axe" steckt in "Schweinshaxe". Was die Regeln oder ein
  /// Grundartikel schon kennen (Persil, Haribo …), steht hier nicht.
  static const List<(List<String>, String, String)> _brands = [
    (['calgon', 'durgol'], 'bild:entkalker', _drogerie),
    (['frosch', 'der general', 'ajax', 'sidolin', 'cif', 'dr beckmann'], 'bild:allzweckreiniger', _drogerie),
    (['wc ente', 'bref'], 'bild:wc-reiniger', _drogerie),
    (['viss', 'cillit bang', 'biff', 'antikal'], 'bild:badreiniger', _drogerie),
    (['air wick', 'ambi pur'], 'bild:spraydose', _drogerie),
    (['spee', 'dash', 'weißer riese', 'omo', 'denkmit'], 'bild:waschmittel', _drogerie),
    (['perwoll', 'coral'], 'bild:colorwaschmittel', _drogerie),
    (['vernel', 'kuschelweich'], 'bild:weichspueler', _drogerie),
    (['palmolive'], 'bild:spuelmittel', _drogerie),
    (['kleenex'], 'bild:taschentuecher', _drogerie),
    (['plenty'], 'bild:kuechenrolle', _drogerie),
    (['charmin', 'hakle'], 'bild:toilettenpapier', _drogerie),
    (['vileda', 'spontex'], 'bild:schwaemme', _drogerie),
    (['swiffer'], 'bild:besen', _drogerie),
    (['toppits'], 'bild:alufolie', _drogerie),
    (['bebe', 'neutrogena'], 'bild:creme', _drogerie),
    (['dove'], 'bild:seife', _drogerie),
    (['always', 'tampax', 'carefree'], 'bild:damenhygiene', _drogerie),
    (['aronal', 'odol', 'sensodyne', 'blend-a-med'], 'bild:zahnpasta', _drogerie),
    (['oral-b', 'dr best'], 'bild:zahnbuerste', _drogerie),
    (['wilkinson'], 'bild:rasierer', _drogerie),
    (['schauma', 'head & shoulders', 'pantene'], 'bild:shampoo', _drogerie),
    (['axe', 'duschdas'], 'bild:duschgel', _drogerie),
    (['hansaplast'], 'bild:hausapotheke', _drogerie),
    (['hipp', 'alete'], 'bild:babynahrung', Warengruppe.baby),
    (['aptamil', 'milupa'], 'bild:babymilch', Warengruppe.baby),
    (['sheba', 'kitekat'], 'bild:katzenfutter', Warengruppe.tier),
    (['frolic', 'cesar'], 'bild:hundefutter', Warengruppe.tier),
    (['catsan'], 'bild:streu', Warengruppe.tier),
    (['nusspli'], 'bild:nusscreme', _vorrat),
    (['barilla'], 'bild:spaghetti', _vorrat),
    (['heinz'], 'bild:ketchup', _vorrat),
    (['knorr'], 'bild:fix-produkte', _vorrat),
    (['mirácoli', 'miracoli'], 'bild:spaghetti', _vorrat),
    (['rama', 'lätta', 'laetta'], 'bild:margarine', _molkerei),
    (['exquisa'], 'bild:frischkaese', _molkerei),
    (['alpro'], 'bild:pflanzenmilch', _molkerei),
    (['capri sun', 'granini'], 'bild:saft', _getraenke),
    (['katjes'], 'bild:gummibaerchen', _suess),
    (['chio'], 'bild:chips', _suess),
    (['ricola', 'mentos'], 'bild:bonbons', _suess),
    (['bitburger', 'becks', "beck's", 'warsteiner', 'augustiner'], 'bild:bier', _getraenke),
    (['evian', 'vittel'], 'bild:wasser', _getraenke),
    (['dallmayr', 'melitta'], 'bild:kaffee', _getraenke),
  ];

  /// (Marke in Suchform, Icon, Warengruppe), längste zuerst ("wc ente").
  static final _brandKeys = [
    for (final (words, icon, cat) in _brands)
      for (final w in words) (_plain(w), icon, cat),
  ]..sort((a, b) => b.$1.length.compareTo(a.$1.length));

  static String _plain(String s) => Grundartikel.normalize(s).replaceAll('-', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

  static const _nonFood = {_drogerie, Warengruppe.baby, Warengruppe.tier};
  static const _pantry = {_vorrat, Warengruppe.backen};

  /// Marken, die auch etwas anderes heißen: Nennt der Text sonst einen
  /// bekannten Artikel, gilt der ("Cesar Wrap", "Augustiner Brot").
  static const _ambiguous = {'cesar', 'augustiner'};

  /// "Barilla Lasagne" sind keine Spaghetti, "Ricola Tee" ist kein Bonbon.
  /// Obst zählt hier nicht, das ist nur die Sorte ("Ricola Zitrone").
  static const _ambiguousNotFruit = {'barilla', 'ricola'};

  /// Hier gewinnt nur Süßes ("Haribo Frosch", "Dove Schokolade"), Obst ist Duft ("Frosch Zitrone").
  static const _ambiguousSweet = {'frosch', 'dove'};

  /// Marke im Text. Das Wort daneben zählt zuerst ("Frosch Spülmittel" ist
  /// Spülmittel), aber nicht, wenn es nur Duft oder Geschmack ist
  /// ("Palmolive Milch & Honig" ist keine Milch).
  static (String, String)? _matchBrand(String text) {
    final n = ' ${_plain(text)} ';
    for (final (word, icon, cat) in _brandKeys) {
      if (!n.contains(' $word ')) continue;
      final rest = _withoutBrand(text, word);
      final m = rest.isEmpty ? null : _matchItem(rest);
      if (m != null && (_ambiguous.contains(word) || (_ambiguousNotFruit.contains(word) && m.$2 != _obst) || (_ambiguousSweet.contains(word) && m.$2 == _suess) || m.$2 == cat || _nonFood.contains(m.$2) || (_pantry.contains(m.$2) && _pantry.contains(cat)))) return m;
      return (icon, cat);
    }
    return null;
  }

  /// Text ohne die Marke, Umlaute bleiben für die Wortregeln erhalten.
  static String _withoutBrand(String text, String brand) {
    final words = text.split(RegExp(r'[\s\-]+'));
    for (var i = 0; i < words.length; i++) {
      for (var j = i + 1; j <= words.length; j++) {
        if (_plain(words.sublist(i, j).join(' ')) == brand) return [...words.take(i), ...words.skip(j)].join(' ').trim();
      }
    }
    return '';
  }

  static (String, String)? _matchItem(String text) {
    final g = Grundartikel.find(text);
    return g != null ? (g.icon, g.category) : _matchRules(text);
  }

  /// Icon und Warengruppe aus dem Text: zuerst der Grundartikel, den er genau
  /// nennt (Gurke, Klopapier …), dann Marken, dann zusammengesetzte Wörter
  /// und die Wortregeln oben.
  static (String, String)? _match(String text) {
    final g = Grundartikel.exact(text);
    if (g != null) return (g.icon, g.category);
    return _matchBrand(text) ?? _matchItem(text);
  }

  /// "Nudeln · Barilla Spaghetti": das Bild der genauen Sorte, wenn sie zur
  /// selben Warengruppe gehört, sonst das des Artikels vor dem Trenner.
  static String? _refinedIcon(String text) {
    final cut = text.indexOf(' · ');
    if (cut < 0) return null;
    final head = _match(text.substring(0, cut));
    if (head == null) return null;
    if (text.substring(0, cut) != 'Hackfleisch') {
      for (final w in text.substring(cut + 3).split(RegExp(r'[^A-Za-zÄÖÜäöüß0-9]+')).reversed) {
        final g = w.length > 4 ? Grundartikel.find(w) : null;
        if (g != null && g.category == head.$2) return g.icon;
      }
    }
    return head.$1;
  }

  static (String, String)? _matchRules(String text) {
    final n = ' ${text.toLowerCase()} ';
    for (final (words, icon, cat) in _rules) {
      for (final w in words) {
        if (n.contains(w)) return (icon, cat);
      }
    }
    return null;
  }

  /// Icon für einen Artikel: eigenes Icon, sonst das der Warengruppe, sonst die Einkaufstüte.
  /// Bei Freitext (Text ≠ Produktname) zählt, was der Nutzer geschrieben hat:
  /// "saft" bleibt Saft, auch wenn der Katalog "Thunfisch in eigenem Saft" vorschlägt.
  static String iconFor(String text, {Product? product}) {
    final refined = _refinedIcon(text);
    if (refined != null) return refined;
    final explicit = product == null || product.name == text;
    final m = explicit ? _match(product?.name ?? text) : (_match(text) ?? _match(product.name));
    if (m != null) return m.$1;
    final cat = _byId(product?.categoryId);
    return cat?.icon ?? fallbackIcon;
  }

  /// Warengruppe: bei Freitext aus dem Text, sonst aus dem Katalog.
  static ItemCategory categoryFor(String text, {Product? product}) {
    if (product != null && product.name != text) {
      final fromText = _byId(_match(text)?.$2);
      if (fromText != null) return fromText;
    }
    final fromCatalog = _byId(product?.categoryId);
    if (fromCatalog != null) return fromCatalog;
    return _byId(_match(text)?.$2) ?? other;
  }

  /// true, wenn der Text klar zu einer anderen Warengruppe gehört als das
  /// zugeordnete Produkt (Hinweis auf eine falsche Zuordnung).
  /// Nur Warengruppen, die es auch im Preis-Katalog gibt, zählen ("TK-Erbsen"
  /// steht in der Liste unter Tiefkühl, im Katalog evtl. unter Vorrat).
  static bool contradicts(String text, Product product) {
    // Derselbe Artikel, nur anders einsortiert ("Haferflocken"): kein Widerspruch
    if (Grundartikel.exact(text)?.isProduct(product.name, product.aliases) == true) return false;
    final fromText = _match(text)?.$2;
    return fromText != null &&
        product.categoryId != null &&
        Warengruppe.katalog.contains(fromText) &&
        Warengruppe.katalog.contains(product.categoryId) &&
        fromText != product.categoryId;
  }

  static ItemCategory? _byId(String? id) {
    if (id == null) return null;
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  static ItemCategory byId(String id) => _byId(id) ?? other;

  /// Standard-Reihenfolge der Warengruppen (ungefährer Weg durch den Markt).
  static List<String> get defaultOrder => [for (final c in categories) c.id, other.id];
}
