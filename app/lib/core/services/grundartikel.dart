// app/lib/core/services/grundartikel.dart
//
// Alltagsartikel wie bei Bring!: Name, Icon, Warengruppe, Synonyme. Getrennt
// vom Preis-Katalog (products_seed_250.json). Ein Listeneintrag, der hier
// steht, gilt als bekannt (Icon, Warengruppe, kein "Bitte prüfen"), auch ohne
// Preis. Selbst zusammengestellt nach typischen deutschen Einkaufslisten.
//
// Erkennung ([Grundartikel.find]): Name oder Synonym, einfache Mehrzahl
// ("Gurken"), ae/oe/ue/ss statt Umlaut, "Bio " davor, einzelne Wörter
// ("frische Gurke") und zusammengesetzte Wörter über das Wortende
// ("Salatgurke" → Gurke, mindestens 4 Buchstaben). Ausnahmen, bei denen das
// Wortende täuscht (Erdnussbutter, Kokosmilch), stehen als eigene Einträge.
// Fehlt etwas: eine Zeile ergänzen.

import 'package:flutter/foundation.dart';

/// Warengruppen-IDs. Die ersten acht sind die des Preis-Katalogs.
class Warengruppe {
  Warengruppe._();
  static const obst = '11111111-0000-0000-0000-000000000001';
  static const molkerei = '11111111-0000-0000-0000-000000000002';
  static const brot = '11111111-0000-0000-0000-000000000003';
  static const fleisch = '11111111-0000-0000-0000-000000000004';
  static const vorrat = '11111111-0000-0000-0000-000000000005';
  static const suess = '11111111-0000-0000-0000-000000000006';
  static const getraenke = '11111111-0000-0000-0000-000000000007';
  static const drogerie = '11111111-0000-0000-0000-000000000008';
  // Nur für die Liste (gibt es im Preis-Katalog nicht)
  static const tiefkuehl = 'tiefkuehl';
  static const backen = 'gewuerze_backen';
  static const baby = 'baby';
  static const tier = 'tier';

  /// Gruppen, die es auch im Preis-Katalog gibt (für Widerspruchs-Prüfung).
  static const katalog = {obst, molkerei, brot, fleisch, vorrat, suess, getraenke, drogerie};
}

@immutable
class Grundartikel {
  final String name;
  final String icon;
  final String category;
  final List<String> synonyms;
  const Grundartikel(this.name, this.icon, this.category, [this.synonyms = const []]);

  static const _o = Warengruppe.obst;
  static const _m = Warengruppe.molkerei;
  static const _b = Warengruppe.brot;
  static const _f = Warengruppe.fleisch;
  static const _v = Warengruppe.vorrat;
  static const _s = Warengruppe.suess;
  static const _g = Warengruppe.getraenke;
  static const _d = Warengruppe.drogerie;
  static const _t = Warengruppe.tiefkuehl;
  static const _w = Warengruppe.backen;
  static const _k = Warengruppe.baby;
  static const _h = Warengruppe.tier;

  static const all = <Grundartikel>[
    // ── Obst ──────────────────────────────────────────────────────────────
    Grundartikel('Äpfel', '🍎', _o, ['apfel']),
    Grundartikel('Birnen', '🍐', _o, ['birne']),
    Grundartikel('Bananen', '🍌', _o, ['banane']),
    Grundartikel('Orangen', '🍊', _o, ['orange', 'apfelsine', 'apfelsinen']),
    Grundartikel('Mandarinen', '🍊', _o, ['mandarine', 'clementinen', 'clementine', 'klementinen']),
    Grundartikel('Zitronen', '🍋', _o, ['zitrone']),
    Grundartikel('Limetten', '🍋', _o, ['limette']),
    Grundartikel('Grapefruit', '🍊', _o),
    Grundartikel('Weintrauben', '🍇', _o, ['trauben', 'traube', 'weintraube']),
    Grundartikel('Erdbeeren', '🍓', _o, ['erdbeere']),
    Grundartikel('Himbeeren', '🫐', _o, ['himbeere']),
    Grundartikel('Heidelbeeren', '🫐', _o, ['blaubeeren', 'blaubeere', 'heidelbeere']),
    Grundartikel('Brombeeren', '🫐', _o, ['brombeere']),
    Grundartikel('Johannisbeeren', '🫐', _o, ['johannisbeere']),
    Grundartikel('Kirschen', '🍒', _o, ['kirsche']),
    Grundartikel('Pfirsiche', '🍑', _o, ['pfirsich']),
    Grundartikel('Nektarinen', '🍑', _o, ['nektarine']),
    Grundartikel('Aprikosen', '🍑', _o, ['aprikose', 'marillen']),
    Grundartikel('Pflaumen', '🍑', _o, ['pflaume', 'zwetschgen', 'zwetschge', 'zwetschen']),
    Grundartikel('Kiwis', '🥝', _o, ['kiwi']),
    Grundartikel('Ananas', '🍍', _o),
    Grundartikel('Mango', '🥭', _o, ['mangos']),
    Grundartikel('Melone', '🍉', _o, ['wassermelone', 'honigmelone', 'melonen']),
    Grundartikel('Avocado', '🥑', _o, ['avocados']),
    Grundartikel('Granatapfel', '🍎', _o),
    Grundartikel('Feigen', '🍑', _o, ['feige']),
    Grundartikel('Datteln', '🌴', _o, ['dattel']),
    Grundartikel('Rhabarber', '🌿', _o),
    Grundartikel('Obst', '🍎', _o, ['früchte', 'obstsalat']),
    // ── Gemüse ────────────────────────────────────────────────────────────
    Grundartikel('Kartoffeln', '🥔', _o, ['kartoffel', 'erdäpfel', 'drillinge']),
    Grundartikel('Süßkartoffeln', '🍠', _o, ['süßkartoffel']),
    Grundartikel('Zwiebeln', '🧅', _o, ['zwiebel', 'rote zwiebeln', 'schalotten', 'schalotte']),
    Grundartikel('Frühlingszwiebeln', '🧅', _o, ['lauchzwiebeln', 'frühlingszwiebel']),
    Grundartikel('Knoblauch', '🧄', _o, ['knoblauchzehen']),
    Grundartikel('Ingwer', '🫚', _o),
    Grundartikel('Möhren', '🥕', _o, ['möhre', 'karotten', 'karotte', 'mohrrüben']),
    Grundartikel('Tomaten', '🍅', _o, ['tomate', 'cherrytomaten', 'cocktailtomaten', 'rispentomaten']),
    Grundartikel('Gurke', '🥒', _o, ['gurken', 'salatgurke', 'minigurken']),
    Grundartikel('Paprika', '🫑', _o, ['paprikaschote', 'paprikaschoten', 'spitzpaprika']),
    Grundartikel('Zucchini', '🥒', _o),
    Grundartikel('Aubergine', '🍆', _o, ['auberginen']),
    Grundartikel('Brokkoli', '🥦', _o, ['broccoli']),
    Grundartikel('Blumenkohl', '🥦', _o),
    Grundartikel('Rosenkohl', '🥬', _o),
    Grundartikel('Weißkohl', '🥬', _o, ['kohl', 'spitzkohl']),
    Grundartikel('Rotkohl', '🥬', _o, ['blaukraut', 'rotkraut']),
    Grundartikel('Wirsing', '🥬', _o),
    Grundartikel('Grünkohl', '🥬', _o),
    Grundartikel('Kohlrabi', '🥬', _o),
    Grundartikel('Lauch', '🥬', _o, ['porree']),
    Grundartikel('Sellerie', '🥬', _o, ['staudensellerie', 'knollensellerie']),
    Grundartikel('Fenchel', '🥬', _o),
    Grundartikel('Spinat', '🥬', _o, ['babyspinat', 'blattspinat']),
    Grundartikel('Salat', '🥬', _o, ['kopfsalat', 'eisbergsalat', 'feldsalat', 'rucola', 'romanasalat', 'salatherzen', 'pflücksalat']),
    Grundartikel('Champignons', '🍄', _o, ['champignon', 'pilze', 'pilz', 'braune champignons']),
    Grundartikel('Mais', '🌽', _o, ['maiskolben']),
    Grundartikel('Erbsen', '🫛', _o, ['zuckerschoten']),
    Grundartikel('Bohnen', '🫘', _o, ['grüne bohnen', 'buschbohnen']),
    Grundartikel('Kürbis', '🎃', _o, ['hokkaido', 'butternut']),
    Grundartikel('Rote Bete', '🟣', _o, ['rote beete']),
    Grundartikel('Radieschen', '🔴', _o),
    Grundartikel('Rettich', '🥕', _o),
    Grundartikel('Pastinaken', '🥕', _o, ['pastinake']),
    Grundartikel('Spargel', '🌱', _o),
    Grundartikel('Chili', '🌶️', _o, ['chilischoten', 'peperoni', 'jalapenos']),
    Grundartikel('Petersilie', '🌿', _o),
    Grundartikel('Schnittlauch', '🌿', _o),
    Grundartikel('Basilikum', '🌿', _o),
    Grundartikel('Dill', '🌿', _o),
    Grundartikel('Koriander', '🌿', _o),
    Grundartikel('Minze', '🌿', _o, ['pfefferminze']),
    Grundartikel('Kräuter', '🌿', _o, ['frische kräuter', 'kräutertopf']),
    Grundartikel('Sprossen', '🌱', _o),
    Grundartikel('Gemüse', '🥦', _o, ['suppengrün', 'wokgemüse']),
    // ── Brot & Backwaren ──────────────────────────────────────────────────
    Grundartikel('Brot', '🍞', _b, ['vollkornbrot', 'mischbrot', 'roggenbrot', 'bauernbrot', 'dinkelbrot']),
    Grundartikel('Toast', '🍞', _b, ['toastbrot', 'sandwichtoast']),
    Grundartikel('Brötchen', '🥖', _b, ['semmeln', 'semmel', 'schrippen', 'aufbackbrötchen', 'weckle']),
    Grundartikel('Baguette', '🥖', _b),
    Grundartikel('Croissants', '🥐', _b, ['croissant']),
    Grundartikel('Brezeln', '🥨', _b, ['brezel', 'laugenbrezel', 'laugenbrötchen', 'brezn']),
    Grundartikel('Knäckebrot', '🍘', _b),
    Grundartikel('Zwieback', '🍞', _b),
    Grundartikel('Wraps', '🌯', _b, ['tortillas', 'tortilla']),
    Grundartikel('Fladenbrot', '🫓', _b, ['pita']),
    Grundartikel('Pizzateig', '🍕', _b, ['pizzaboden']),
    Grundartikel('Blätterteig', '🥐', _b),
    Grundartikel('Kuchen', '🍰', _b, ['torte']),
    Grundartikel('Hefezopf', '🍞', _b),
    Grundartikel('Paniermehl', '🍞', _b, ['semmelbrösel']),
    // ── Molkerei & Eier ───────────────────────────────────────────────────
    Grundartikel('Milch', '🥛', _m, ['vollmilch', 'h-milch', 'frischmilch', 'fettarme milch', 'laktosefreie milch']),
    Grundartikel('Hafermilch', '🥛', _m, ['haferdrink', 'mandelmilch', 'sojamilch', 'pflanzendrink', 'mandeldrink', 'sojadrink']),
    Grundartikel('Butter', '🧈', _m, ['süßrahmbutter', 'kräuterbutter']),
    Grundartikel('Margarine', '🧈', _m, ['pflanzenmargarine']),
    Grundartikel('Eier', '🥚', _m, ['ei', 'freilandeier', 'bio eier']),
    Grundartikel('Käse', '🧀', _m, ['gouda', 'emmentaler', 'scheibenkäse', 'reibekäse', 'bergkäse', 'edamer', 'käseaufschnitt']),
    Grundartikel('Parmesan', '🧀', _m, ['grana padano', 'pecorino']),
    Grundartikel('Mozzarella', '🧀', _m, ['burrata']),
    Grundartikel('Feta', '🧀', _m, ['schafskäse', 'hirtenkäse']),
    Grundartikel('Frischkäse', '🧀', _m, ['philadelphia', 'hüttenkäse', 'körniger frischkäse']),
    Grundartikel('Camembert', '🧀', _m, ['brie']),
    Grundartikel('Quark', '🥣', _m, ['magerquark', 'speisequark', 'skyr']),
    Grundartikel('Joghurt', '🥣', _m, ['naturjoghurt', 'griechischer joghurt', 'fruchtjoghurt', 'jogurt']),
    Grundartikel('Sahne', '🥛', _m, ['schlagsahne', 'kochsahne', 'schmand', 'saure sahne', 'crème fraîche', 'creme fraiche']),
    Grundartikel('Pudding', '🍮', _m, ['grießpudding', 'milchreis', 'dessert']),
    Grundartikel('Buttermilch', '🥛', _m, ['kefir', 'ayran']),
    Grundartikel('Kokosmilch', '🥥', _v),
    // ── Fleisch, Fisch & Veggie ───────────────────────────────────────────
    Grundartikel('Hähnchen', '🍗', _f, ['hähnchenbrust', 'hühnchen', 'hühnerbrust', 'hähnchenschenkel', 'chicken']),
    Grundartikel('Hackfleisch', '🥩', _f, ['hack', 'gehacktes', 'rinderhack', 'gemischtes hack']),
    Grundartikel('Rindfleisch', '🥩', _f, ['steak', 'rinderhüfte', 'gulasch', 'rouladen']),
    Grundartikel('Schweinefleisch', '🥩', _f, ['schnitzel', 'kotelett', 'schweinefilet', 'nackensteak']),
    Grundartikel('Putenfleisch', '🍗', _f, ['pute', 'putenbrust', 'putenschnitzel']),
    Grundartikel('Würstchen', '🌭', _f, ['wiener', 'bockwurst', 'würstchen', 'frankfurter', 'grillwurst']),
    Grundartikel('Bratwurst', '🌭', _f, ['bratwürste', 'rostbratwurst']),
    Grundartikel('Speck', '🥓', _f, ['bacon', 'schinkenwürfel', 'speckwürfel']),
    Grundartikel('Schinken', '🥓', _f, ['kochschinken', 'katenschinken', 'serrano', 'parmaschinken']),
    Grundartikel('Salami', '🍕', _f),
    Grundartikel('Aufschnitt', '🥪', _f, ['wurst', 'wurstaufschnitt', 'mortadella', 'lyoner', 'fleischwurst']),
    Grundartikel('Leberwurst', '🥪', _f, ['teewurst', 'mettwurst']),
    Grundartikel('Lachs', '🐟', _f, ['räucherlachs', 'lachsfilet']),
    Grundartikel('Fisch', '🐟', _f, ['fischfilet', 'seelachs', 'kabeljau', 'forelle', 'hering', 'matjes']),
    Grundartikel('Garnelen', '🦐', _f, ['shrimps', 'krabben', 'scampi']),
    Grundartikel('Thunfisch', '🐟', _v, ['thunfischdose']),
    Grundartikel('Tofu', '🧊', _f, ['räuchertofu']),
    Grundartikel('Veggie-Hack', '🌱', _f, ['vegane wurst', 'veggie burger', 'fleischersatz', 'seitan', 'tempeh']),
    // ── Tiefkühl ──────────────────────────────────────────────────────────
    Grundartikel('Pizza', '🍕', _t, ['tiefkühlpizza', 'tk-pizza', 'tk pizza']),
    Grundartikel('Pommes', '🍟', _t, ['pommes frites', 'kroketten', 'rösti', 'wedges']),
    Grundartikel('Fischstäbchen', '🐟', _t),
    Grundartikel('Tiefkühlgemüse', '🥦', _t, ['tk-gemüse', 'tk gemüse', 'rahmspinat', 'erbsen tk', 'buttergemüse']),
    Grundartikel('Beeren TK', '🫐', _t, ['tk-beeren', 'tiefkühlbeeren', 'tk obst']),
    Grundartikel('Eis', '🍦', _t, ['speiseeis', 'eiscreme', 'magnum', 'eis am stiel']),
    Grundartikel('Eiswürfel', '🧊', _t),
    Grundartikel('Lasagne', '🍝', _t, ['fertiggericht', 'tiefkühlgericht']),
    Grundartikel('Baguettes TK', '🥖', _t, ['ofenbaguette', 'pizzabaguette']),
    // ── Vorrat & Teigwaren ────────────────────────────────────────────────
    Grundartikel('Nudeln', '🍝', _v, ['spaghetti', 'penne', 'fusilli', 'pasta', 'tagliatelle', 'makkaroni', 'farfalle', 'spätzle', 'tortellini', 'gnocchi', 'lasagneplatten']),
    Grundartikel('Reis', '🍚', _v, ['basmatireis', 'jasminreis', 'risottoreis', 'milchreis trocken', 'langkornreis']),
    Grundartikel('Couscous', '🍚', _v, ['bulgur', 'quinoa', 'hirse', 'polenta']),
    Grundartikel('Haferflocken', '🥣', _v, ['porridge', 'hafer']),
    Grundartikel('Müsli', '🥣', _v, ['granola', 'knuspermüsli']),
    Grundartikel('Cornflakes', '🥣', _v, ['frühstücksflocken', 'cerealien', 'cereals']),
    Grundartikel('Mehl', '🌾', _w, ['weizenmehl', 'dinkelmehl', 'vollkornmehl', 'type 405']),
    Grundartikel('Zucker', '🧂', _w, ['puderzucker', 'brauner zucker', 'rohrzucker', 'vanillezucker', 'gelierzucker']),
    Grundartikel('Salz', '🧂', _w, ['meersalz', 'jodsalz']),
    Grundartikel('Pfeffer', '🧂', _w, ['pfefferkörner']),
    Grundartikel('Gewürze', '🧂', _w, ['paprikapulver', 'curry', 'currypulver', 'zimt', 'oregano', 'kreuzkümmel', 'kurkuma', 'muskat', 'thymian', 'rosmarin', 'chiliflocken', 'italienische kräuter', 'gewürzmischung']),
    Grundartikel('Brühe', '🍲', _w, ['gemüsebrühe', 'hühnerbrühe', 'rinderbrühe', 'bouillon', 'fond']),
    Grundartikel('Backpulver', '🧁', _w, ['natron', 'hefe', 'trockenhefe', 'frischhefe', 'speisestärke', 'stärke', 'gelatine']),
    Grundartikel('Schokostreusel', '🧁', _w, ['streusel', 'zuckerstreusel', 'kuvertüre', 'backschokolade', 'puddingpulver', 'tortenguss']),
    Grundartikel('Nüsse', '🥜', _v, ['walnüsse', 'haselnüsse', 'mandeln', 'cashews', 'erdnüsse', 'pistazien', 'nussmischung', 'studentenfutter']),
    Grundartikel('Rosinen', '🍇', _v, ['trockenfrüchte', 'cranberries']),
    Grundartikel('Öl', '🫒', _v, ['olivenöl', 'sonnenblumenöl', 'rapsöl', 'speiseöl', 'bratöl', 'kokosöl', 'sesamöl']),
    Grundartikel('Essig', '🍶', _v, ['balsamico', 'apfelessig', 'weißweinessig', 'kräuteressig']),
    Grundartikel('Senf', '🌭', _v, ['mittelscharfer senf', 'dijonsenf']),
    Grundartikel('Ketchup', '🍅', _v, ['tomatenketchup', 'currysauce', 'curryketchup']),
    Grundartikel('Mayonnaise', '🥚', _v, ['mayo', 'remoulade', 'aioli']),
    Grundartikel('Sojasauce', '🍶', _v, ['sojasoße', 'teriyaki', 'sriracha']),
    Grundartikel('Tomatenmark', '🍅', _v),
    Grundartikel('Dosentomaten', '🥫', _v, ['passierte tomaten', 'gehackte tomaten', 'passata', 'tomatensauce', 'pizzatomaten']),
    Grundartikel('Pesto', '🌿', _v, ['pesto rosso', 'pesto genovese']),
    Grundartikel('Nudelsauce', '🥫', _v, ['pastasauce', 'bolognese', 'arrabbiata', 'grillsauce', 'bbq sauce', 'salatdressing', 'dressing']),
    Grundartikel('Konserven', '🥫', _v, ['dosen', 'kidneybohnen', 'kichererbsen', 'mais dose', 'weiße bohnen', 'linsen', 'sauerkraut', 'rotkohl glas', 'eintopf', 'ravioli']),
    Grundartikel('Gewürzgurken', '🥒', _v, ['essiggurken', 'cornichons', 'oliven', 'kapern', 'peperoni glas']),
    Grundartikel('Suppe', '🍲', _v, ['instantsuppe', 'tütensuppe', 'nudelsuppe', 'ramen', 'fertigsuppe']),
    Grundartikel('Marmelade', '🍓', _v, ['konfitüre', 'gelee', 'fruchtaufstrich']),
    Grundartikel('Honig', '🍯', _v, ['ahornsirup', 'agavendicksaft', 'sirup']),
    Grundartikel('Nutella', '🍫', _v, ['nussnougatcreme', 'schokocreme', 'nougatcreme']),
    Grundartikel('Erdnussbutter', '🥜', _v, ['erdnusscreme', 'peanutbutter', 'tahini']),
    Grundartikel('Brotaufstrich', '🥪', _v, ['aufstrich', 'hummus', 'veganer aufstrich']),
    Grundartikel('Kartoffelpüree', '🥔', _v, ['püree', 'kartoffelpüreepulver', 'knödel', 'klöße']),
    // ── Süßes & Snacks ────────────────────────────────────────────────────
    Grundartikel('Schokolade', '🍫', _s, ['tafelschokolade', 'zartbitter', 'vollmilchschokolade', 'milka', 'ritter sport', 'schokoriegel']),
    Grundartikel('Kekse', '🍪', _s, ['keks', 'butterkekse', 'cookies', 'leibniz', 'waffeln', 'kekse']),
    Grundartikel('Gummibärchen', '🐻', _s, ['gummibärchen', 'haribo', 'fruchtgummi', 'lakritz', 'weingummi']),
    Grundartikel('Bonbons', '🍬', _s, ['kaugummi', 'lutscher', 'pfefferminz']),
    Grundartikel('Chips', '🥔', _s, ['kartoffelchips', 'pringles', 'tortillachips', 'nachos']),
    Grundartikel('Salzstangen', '🥨', _s, ['salzbrezeln', 'erdnussflips', 'flips', 'cracker', 'knabberzeug', 'snacks']),
    Grundartikel('Popcorn', '🍿', _s),
    Grundartikel('Müsliriegel', '🍫', _s, ['proteinriegel', 'riegel', 'energieriegel']),
    Grundartikel('Pralinen', '🍫', _s, ['merci', 'ferrero', 'mon chéri']),
    Grundartikel('Lebkuchen', '🍪', _s, ['spekulatius', 'stollen', 'dominosteine', 'plätzchen']),
    // ── Getränke & Kaffee ─────────────────────────────────────────────────
    Grundartikel('Wasser', '💧', _g, ['mineralwasser', 'sprudel', 'stilles wasser', 'sprudelwasser', 'medium']),
    Grundartikel('Saft', '🧃', _g, ['orangensaft', 'apfelsaft', 'multivitaminsaft', 'traubensaft', 'nektar', 'o-saft', 'direktsaft']),
    Grundartikel('Apfelschorle', '🧃', _g, ['schorle', 'saftschorle']),
    Grundartikel('Cola', '🥤', _g, ['coca-cola', 'cola zero', 'pepsi']),
    Grundartikel('Limonade', '🥤', _g, ['limo', 'fanta', 'sprite', 'spezi', 'eistee', 'ice tea', 'bitter lemon', 'tonic']),
    Grundartikel('Energydrink', '⚡', _g, ['energy drink', 'red bull', 'monster']),
    Grundartikel('Bier', '🍺', _g, ['pils', 'weizen', 'radler', 'alkoholfreies bier', 'helles', 'kasten bier']),
    Grundartikel('Wein', '🍷', _g, ['rotwein', 'weißwein', 'rosé', 'rose', 'sekt', 'prosecco', 'glühwein']),
    Grundartikel('Spirituosen', '🥃', _g, ['schnaps', 'wodka', 'gin', 'rum', 'whisky', 'likör', 'aperol']),
    Grundartikel('Kaffee', '☕', _g, ['kaffeebohnen', 'espresso', 'kaffeepads', 'kaffeekapseln', 'gemahlener kaffee', 'instantkaffee', 'filterkaffee']),
    Grundartikel('Tee', '🍵', _g, ['schwarzer tee', 'grüner tee', 'kräutertee', 'früchtetee', 'pfefferminztee', 'kamillentee', 'teebeutel']),
    Grundartikel('Kakao', '☕', _g, ['kakaopulver', 'kaba', 'trinkschokolade']),
    Grundartikel('Kaffeesahne', '🥛', _m, ['kondensmilch', 'kaffeeweißer']),
    Grundartikel('Sirup Getränk', '🧃', _g, ['getränkesirup', 'sodastream sirup']),
    // ── Drogerie & Haushalt ───────────────────────────────────────────────
    Grundartikel('Toilettenpapier', '🧻', _d, ['klopapier', 'klorolle', 'toilettenpapier']),
    Grundartikel('Küchenrolle', '🧻', _d, ['küchenpapier', 'haushaltsrolle', 'zewa']),
    Grundartikel('Taschentücher', '🤧', _d, ['tempo', 'kosmetiktücher']),
    Grundartikel('Feuchtes Toilettenpapier', '🧻', _d, ['feuchttücher klo']),
    Grundartikel('Zahnpasta', '🪥', _d, ['zahncreme', 'zahngel']),
    Grundartikel('Zahnbürste', '🪥', _d, ['zahnbürsten', 'aufsteckbürsten', 'zahnseide', 'mundspülung', 'zahnzwischenraumbürsten']),
    Grundartikel('Duschgel', '🧴', _d, ['duschbad', 'pflegedusche', 'duschcreme']),
    Grundartikel('Shampoo', '🧴', _d, ['haarshampoo', 'spülung', 'conditioner', 'haarkur']),
    Grundartikel('Seife', '🧼', _d, ['handseife', 'flüssigseife', 'seifenspender']),
    Grundartikel('Deo', '🧴', _d, ['deodorant', 'deospray', 'deoroller', 'antitranspirant']),
    Grundartikel('Creme', '🧴', _d, ['bodylotion', 'handcreme', 'gesichtscreme', 'nivea', 'lotion', 'sonnencreme', 'lippenpflege', 'labello']),
    Grundartikel('Rasierer', '🪒', _d, ['rasierklingen', 'rasierschaum', 'rasiergel', 'einwegrasierer']),
    Grundartikel('Wattepads', '⚪', _d, ['wattestäbchen', 'abschminkpads', 'make-up entferner']),
    Grundartikel('Damenhygiene', '🩷', _d, ['tampons', 'binden', 'slipeinlagen', 'menstruationstasse']),
    Grundartikel('Haarpflege', '💇', _d, ['haarspray', 'haargel', 'haarwachs', 'haarfarbe', 'haargummis']),
    Grundartikel('Pflaster', '🩹', _d, ['verbandszeug', 'kopfschmerztabletten', 'ibuprofen', 'paracetamol', 'vitamine', 'nasenspray', 'halstabletten']),
    Grundartikel('Kondome', '🩷', _d),
    Grundartikel('Spülmittel', '🧽', _d, ['spüli', 'pril', 'handspülmittel']),
    Grundartikel('Spülmaschinentabs', '🧽', _d, ['spülmaschinentabs', 'geschirrspültabs', 'tabs', 'somat', 'finish', 'klarspüler', 'spülmaschinensalz', 'regeneriersalz']),
    Grundartikel('Schwämme', '🧽', _d, ['schwamm', 'spülschwamm', 'spültuch', 'spültücher', 'putzlappen', 'mikrofasertuch', 'topfreiniger']),
    Grundartikel('Waschmittel', '🧺', _d, ['vollwaschmittel', 'colorwaschmittel', 'flüssigwaschmittel', 'waschpulver', 'persil', 'ariel', 'pods']),
    Grundartikel('Weichspüler', '🧺', _d, ['lenor', 'wäscheduft', 'fleckenentferner', 'hygienespüler']),
    Grundartikel('Reiniger', '🧴', _d, ['allzweckreiniger', 'badreiniger', 'glasreiniger', 'essigreiniger', 'fettlöser', 'bodenreiniger', 'meister proper', 'scheuermilch', 'entkalker']),
    Grundartikel('WC-Reiniger', '🚽', _d, ['wc reiniger', 'klostein', 'wc-steine', 'wc-ente', 'domestos']),
    Grundartikel('Müllbeutel', '🗑️', _d, ['müllsäcke', 'müllsack', 'mülltüten', 'biobeutel', 'gelbe säcke']),
    Grundartikel('Alufolie', '📦', _d, ['aluminiumfolie']),
    Grundartikel('Frischhaltefolie', '📦', _d, ['klarsichtfolie']),
    Grundartikel('Backpapier', '📦', _d, ['backfolie', 'muffinförmchen']),
    Grundartikel('Gefrierbeutel', '📦', _d, ['zipbeutel', 'brotdosen', 'butterbrotpapier', 'butterbrottüten']),
    Grundartikel('Batterien', '🔋', _d, ['batterie', 'akkus', 'aa batterien', 'aaa batterien']),
    Grundartikel('Glühbirne', '💡', _d, ['leuchtmittel', 'led lampe', 'glühbirnen']),
    Grundartikel('Kerzen', '🕯️', _d, ['teelichter', 'teelicht', 'streichhölzer', 'feuerzeug']),
    Grundartikel('Servietten', '🧻', _d, ['pappteller', 'pappbecher', 'strohhalme', 'partybedarf']),
    Grundartikel('Grillkohle', '🔥', _d, ['grillanzünder', 'anzünder', 'briketts']),
    Grundartikel('Blumen', '💐', _d, ['blumenstrauß', 'pflanzenerde', 'blumenerde', 'dünger']),
    Grundartikel('Geschenkpapier', '🎁', _d, ['geschenk', 'karte', 'glückwunschkarte', 'geschenktüte']),
    // ── Baby ──────────────────────────────────────────────────────────────
    Grundartikel('Windeln', '👶', _k, ['windel', 'pampers', 'pants', 'schwimmwindeln']),
    Grundartikel('Feuchttücher', '👶', _k, ['babytücher', 'pflegetücher']),
    Grundartikel('Babynahrung', '🍼', _k, ['gläschen', 'babybrei', 'milchpulver', 'pre-milch', 'folgemilch', 'quetschie', 'quetschies']),
    Grundartikel('Babypflege', '👶', _k, ['wundschutzcreme', 'babyöl', 'babyshampoo', 'schnuller']),
    // ── Tier ──────────────────────────────────────────────────────────────
    Grundartikel('Katzenfutter', '🐈', _h, ['katzennassfutter', 'katzentrockenfutter', 'katzensnacks', 'whiskas', 'felix']),
    Grundartikel('Katzenstreu', '🐈', _h, ['streu']),
    Grundartikel('Hundefutter', '🐕', _h, ['hundesnacks', 'kauknochen', 'leckerli', 'hundekotbeutel']),
    Grundartikel('Tierfutter', '🐾', _h, ['vogelfutter', 'fischfutter', 'nagerfutter', 'heu', 'kleintierstreu']),
  ];

  // ── Erkennung ────────────────────────────────────────────────────────────

  static Map<String, Grundartikel>? _index;
  static List<String>? _suffixKeys;

  static String _norm(String s) => s
      .toLowerCase()
      .replaceAll('ae', 'ä')
      .replaceAll('oe', 'ö')
      .replaceAll('ue', 'ü')
      .replaceAll(RegExp(r'[^a-z0-9äöüß\- ]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  /// Einfache Mehr- und Einzahl: Gurke ↔ Gurken, Ei ↔ Eier, Apfel ↔ Äpfel steht als Synonym.
  static Iterable<String> _forms(String key) sync* {
    yield key;
    // Kurze Wörter ("Ei") nicht abwandeln, sonst wird "ein" zu Eier
    if (key.contains(' ') || key.length < 3) return;
    yield '${key}n';
    yield '${key}en';
    yield '${key}s';
    yield '${key}e';
    if (key.endsWith('en')) yield key.substring(0, key.length - 2);
    if (key.endsWith('n') || key.endsWith('s') || key.endsWith('e')) yield key.substring(0, key.length - 1);
  }

  static Map<String, Grundartikel> get _byKey {
    final cached = _index;
    if (cached != null) return cached;
    final map = <String, Grundartikel>{};
    // Zuerst Namen und Synonyme, danach die abgeleiteten Formen (Namen gewinnen)
    for (final a in all) {
      for (final k in [a.name, ...a.synonyms]) {
        map.putIfAbsent(_norm(k), () => a);
      }
    }
    for (final a in all) {
      for (final k in [a.name, ...a.synonyms]) {
        for (final f in _forms(_norm(k))) {
          map.putIfAbsent(f, () => a);
        }
      }
    }
    _suffixKeys = [for (final k in map.keys) if (k.length >= 4 && !k.contains(' ')) k]
      ..sort((a, b) => b.length.compareTo(a.length));
    return _index = map;
  }

  /// Grundartikel zu einem Listeneintrag, oder null.
  static Grundartikel? find(String text) {
    var t = _norm(text);
    if (t.isEmpty) return null;
    final index = _byKey;
    if (t.startsWith('bio ')) t = t.substring(4);
    final exact = index[t];
    if (exact != null) return exact;
    // Nur ein Wort: zusammengesetzt über das Wortende, "Salatgurke" → Gurke.
    // Mehrere Wörter ("Skyr Erdbeere", "Thunfisch in eigenem Saft") bleiben
    // den Wortregeln in item_icons.dart überlassen, sonst wird Joghurt zu Obst.
    if (t.contains(' ')) return null;
    for (final k in _suffixKeys!) {
      if (t.length > k.length && t.endsWith(k)) return index[k];
    }
    return null;
  }

  /// Vorschläge beim Tippen: Namen, die mit der Eingabe beginnen (dann enthalten).
  static List<Grundartikel> search(String query, {int limit = 5}) {
    final q = _norm(query);
    if (q.length < 2) return const [];
    final starts = <Grundartikel>[];
    final contains = <Grundartikel>[];
    for (final a in all) {
      final keys = [a.name, ...a.synonyms].map(_norm);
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
