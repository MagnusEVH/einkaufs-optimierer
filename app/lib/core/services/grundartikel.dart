// app/lib/core/services/grundartikel.dart
//
// Alltagsartikel wie bei Bring!: Name, Icon, Warengruppe, Synonyme. Getrennt
// vom Preis-Katalog (products_seed_250.json). Ein Listeneintrag, der hier
// steht, gilt als bekannt (Icon, Warengruppe, kein "Bitte prüfen"), auch ohne
// Preis. Selbst zusammengestellt, am 26.12.2026 gegen Warenverzeichnisse und
// regionale Küchenwörter (Topfen, Faschiertes …) auf Lücken geprüft.
//
// Eigener Eintrag statt Synonym, sobald man etwas anderes in den Wagen legt:
// "Gulasch" ist nicht "Rindfleisch". Icons dürfen grob sein (Klasse genügt).
//
// Erkennung ([Grundartikel.find]): Name oder Synonym, einfache Mehrzahl
// ("Gurken"), ae/oe/ue/ss statt Umlaut, "Bio " davor, einzelne Wörter
// ("frische Gurke") und zusammengesetzte Wörter über das Wortende
// ("Biogurke" → Gurke, mindestens 4 Buchstaben). Ausnahmen, bei denen das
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
    // ── Obst ──────────────────────────────────────────────────────────────────
    Grundartikel('Äpfel', '🍎', _o, ['apfel']),
    Grundartikel('Birnen', '🍐', _o, ['birne']),
    Grundartikel('Bananen', '🍌', _o, ['banane']),
    Grundartikel('Orangen', '🍊', _o, ['orange', 'apfelsine', 'apfelsinen', 'blutorangen']),
    Grundartikel('Mandarinen', '🍊', _o, ['mandarine', 'clementinen', 'clementine', 'klementinen', 'satsumas']),
    Grundartikel('Zitronen', '🍋', _o, ['zitrone']),
    Grundartikel('Limetten', '🍋', _o, ['limette']),
    Grundartikel('Grapefruit', '🍊', _o, ['pampelmuse', 'pomelo']),
    Grundartikel('Weintrauben', '🍇', _o, ['trauben', 'traube', 'weintraube']),
    Grundartikel('Erdbeeren', '🍓', _o, ['erdbeere']),
    Grundartikel('Himbeeren', '🫐', _o, ['himbeere']),
    Grundartikel('Heidelbeeren', '🫐', _o, ['blaubeeren', 'blaubeere', 'heidelbeere']),
    Grundartikel('Brombeeren', '🫐', _o, ['brombeere']),
    Grundartikel('Johannisbeeren', '🫐', _o, ['johannisbeere', 'ribisel']),
    Grundartikel('Stachelbeeren', '🫐', _o, ['stachelbeere']),
    Grundartikel('Cranberries', '🫐', _o, ['cranberry', 'preiselbeeren']),
    Grundartikel('Beeren', '🫐', _o, ['beerenmischung', 'beerenmix']),
    Grundartikel('Kirschen', '🍒', _o, ['kirsche', 'süßkirschen', 'sauerkirschen', 'weichseln']),
    Grundartikel('Pfirsiche', '🍑', _o, ['pfirsich', 'plattpfirsiche', 'weinbergpfirsiche']),
    Grundartikel('Nektarinen', '🍑', _o, ['nektarine']),
    Grundartikel('Aprikosen', '🍑', _o, ['aprikose', 'marillen', 'marille']),
    Grundartikel('Pflaumen', '🍑', _o, ['pflaume', 'zwetschgen', 'zwetschge', 'zwetschen', 'mirabellen', 'zwetschken']),
    Grundartikel('Kiwis', '🥝', _o, ['kiwi']),
    Grundartikel('Ananas', '🍍', _o),
    Grundartikel('Mango', '🥭', _o, ['mangos']),
    Grundartikel('Papaya', '🥭', _o),
    Grundartikel('Maracuja', '🥭', _o, ['passionsfrucht', 'physalis', 'litschi', 'sternfrucht', 'drachenfrucht', 'kaktusfeige']),
    Grundartikel('Kaki', '🍅', _o, ['kakis', 'sharon', 'sharonfrucht']),
    Grundartikel('Melone', '🍈', _o, ['honigmelone', 'galiamelone', 'cantaloupe', 'melonen']),
    Grundartikel('Wassermelone', '🍉', _o, ['wassermelonen']),
    Grundartikel('Avocado', '🥑', _o, ['avocados']),
    Grundartikel('Granatapfel', '🍎', _o, ['granatäpfel']),
    Grundartikel('Quitten', '🍐', _o, ['quitte']),
    Grundartikel('Feigen', '🍑', _o, ['feige']),
    Grundartikel('Datteln', '🌴', _o, ['dattel', 'medjool']),
    Grundartikel('Kokosnuss', '🥥', _o, ['kokosnüsse']),
    Grundartikel('Rhabarber', '🌿', _o),
    Grundartikel('Maronen', '🌰', _o, ['maroni', 'esskastanien', 'kastanien']),
    Grundartikel('Obst', '🍎', _o, ['früchte', 'frisches obst']),
    Grundartikel('Obstsalat', '🍓', _o, ['fruchtsalat']),
    // ── Gemüse ────────────────────────────────────────────────────────────────
    Grundartikel('Kartoffeln', '🥔', _o, ['kartoffel', 'erdäpfel', 'drillinge', 'speisekartoffeln', 'festkochende kartoffeln', 'mehlige kartoffeln', 'ofenkartoffeln']),
    Grundartikel('Süßkartoffeln', '🍠', _o, ['süßkartoffel', 'batate']),
    Grundartikel('Zwiebeln', '🧅', _o, ['zwiebel', 'gemüsezwiebel']),
    Grundartikel('Rote Zwiebeln', '🧅', _o, ['rote zwiebel']),
    Grundartikel('Schalotten', '🧅', _o, ['schalotte']),
    Grundartikel('Frühlingszwiebeln', '🧅', _o, ['lauchzwiebeln', 'frühlingszwiebel', 'lauchzwiebel']),
    Grundartikel('Knoblauch', '🧄', _o, ['knoblauchzehen', 'knoblauchknolle']),
    Grundartikel('Ingwer', '🫚', _o, ['ingwerknolle', 'kurkumawurzel']),
    Grundartikel('Möhren', '🥕', _o, ['möhre', 'karotten', 'karotte', 'mohrrüben', 'gelbe rüben', 'bundmöhren']),
    Grundartikel('Tomaten', '🍅', _o, ['tomate', 'rispentomaten', 'fleischtomaten', 'romatomaten', 'strauchtomaten', 'paradeiser']),
    Grundartikel('Cherrytomaten', '🍅', _o, ['cocktailtomaten', 'kirschtomaten', 'datteltomaten', 'snacktomaten']),
    Grundartikel('Gurke', '🥒', _o, ['gurken', 'salatgurke', 'minigurken', 'snackgurken', 'schlangengurke']),
    Grundartikel('Einlegegurken', '🥒', _o, ['einmachgurken']),
    Grundartikel('Paprika', '🫑', _o, ['paprikaschote', 'paprikaschoten', 'rote paprika', 'gelbe paprika', 'grüne paprika']),
    Grundartikel('Spitzpaprika', '🫑', _o, ['minipaprika', 'snackpaprika']),
    Grundartikel('Zucchini', '🥒', _o, ['zucchetti']),
    Grundartikel('Aubergine', '🍆', _o, ['auberginen', 'melanzani']),
    Grundartikel('Brokkoli', '🥦', _o, ['broccoli']),
    Grundartikel('Blumenkohl', '🥦', _o, ['karfiol']),
    Grundartikel('Romanesco', '🥦', _o),
    Grundartikel('Rosenkohl', '🥬', _o, ['kohlsprossen']),
    Grundartikel('Weißkohl', '🥬', _o, ['kohl', 'weißkraut', 'krautkopf']),
    Grundartikel('Spitzkohl', '🥬', _o),
    Grundartikel('Rotkohl', '🥬', _o, ['blaukraut', 'rotkraut', 'apfelrotkohl']),
    Grundartikel('Chinakohl', '🥬', _o),
    Grundartikel('Wirsing', '🥬', _o, ['wirsingkohl']),
    Grundartikel('Grünkohl', '🥬', _o, ['braunkohl']),
    Grundartikel('Schwarzkohl', '🥬', _o, ['palmkohl']),
    Grundartikel('Kohlrabi', '🥬', _o),
    Grundartikel('Steckrübe', '🥔', _o, ['steckrüben', 'kohlrübe']),
    Grundartikel('Lauch', '🥬', _o, ['porree', 'lauchstange']),
    Grundartikel('Sellerie', '🥬', _o, ['knollensellerie', 'sellerieknolle']),
    Grundartikel('Staudensellerie', '🥬', _o, ['stangensellerie', 'bleichsellerie']),
    Grundartikel('Fenchel', '🥬', _o, ['fenchelknolle']),
    Grundartikel('Spinat', '🥬', _o, ['babyspinat', 'blattspinat', 'frischer spinat']),
    Grundartikel('Mangold', '🥬', _o),
    Grundartikel('Artischocken', '🌿', _o, ['artischocke']),
    Grundartikel('Schwarzwurzeln', '🥕', _o, ['schwarzwurzel']),
    Grundartikel('Topinambur', '🥔', _o),
    Grundartikel('Okraschoten', '🫛', _o, ['okra']),
    Grundartikel('Salat', '🥬', _o, ['blattsalat', 'pflücksalat', 'salatmischung', 'salatmix', 'grüner salat', 'lollo rosso', 'lollo bionda', 'batavia']),
    Grundartikel('Kopfsalat', '🥬', _o, ['häuptelsalat']),
    Grundartikel('Eisbergsalat', '🥬', _o, ['eisberg']),
    Grundartikel('Feldsalat', '🥬', _o, ['vogerlsalat', 'rapunzel', 'ackersalat', 'nüsslisalat']),
    Grundartikel('Rucola', '🥬', _o, ['rauke']),
    Grundartikel('Romanasalat', '🥬', _o, ['römersalat', 'salatherzen', 'romanaherzen']),
    Grundartikel('Endiviensalat', '🥬', _o, ['endivie', 'endivien', 'frisée']),
    Grundartikel('Radicchio', '🥬', _o),
    Grundartikel('Chicorée', '🥬', _o),
    Grundartikel('Champignons', '🍄', _o, ['champignon', 'braune champignons']),
    Grundartikel('Pilze', '🍄', _o, ['pilz', 'waldpilze', 'mischpilze', 'austernpilze', 'kräuterseitlinge', 'seitlinge']),
    Grundartikel('Pfifferlinge', '🍄', _o, ['pfifferling', 'eierschwammerl']),
    Grundartikel('Steinpilze', '🍄', _o, ['steinpilz', 'herrenpilze']),
    Grundartikel('Mais', '🌽', _o, ['maiskolben', 'zuckermais']),
    Grundartikel('Erbsen', '🫛', _o, ['erbse', 'zuckererbsen']),
    Grundartikel('Zuckerschoten', '🫛', _o, ['kaiserschoten']),
    Grundartikel('Bohnen', '🫘', _o, ['grüne bohnen', 'buschbohnen', 'brechbohnen', 'stangenbohnen', 'fisolen', 'prinzessbohnen']),
    Grundartikel('Edamame', '🫛', _o),
    Grundartikel('Kürbis', '🎃', _o, ['hokkaido', 'butternut', 'hokkaidokürbis', 'butternutkürbis']),
    Grundartikel('Rote Bete', '🟣', _o, ['rote beete', 'rote rübe', 'rote rüben', 'rande']),
    Grundartikel('Radieschen', '🔴', _o),
    Grundartikel('Rettich', '🥕', _o, ['radi', 'daikon']),
    Grundartikel('Pastinaken', '🥕', _o, ['pastinake', 'petersilienwurzel', 'wurzelpetersilie']),
    Grundartikel('Meerrettich', '🫚', _o, ['kren', 'tafelmeerrettich', 'sahnemeerrettich']),
    Grundartikel('Spargel', '🌱', _o, ['weißer spargel', 'grüner spargel']),
    Grundartikel('Bärlauch', '🌿', _o),
    Grundartikel('Chili', '🌶️', _o, ['chilischoten', 'chilischote', 'jalapenos', 'frische peperoni', 'jalapeño']),
    Grundartikel('Petersilie', '🌿', _o),
    Grundartikel('Schnittlauch', '🌿', _o),
    Grundartikel('Basilikum', '🌿', _o),
    Grundartikel('Dill', '🌿', _o),
    Grundartikel('Koriander', '🌿', _o),
    Grundartikel('Minze', '🌿', _o, ['pfefferminze']),
    Grundartikel('Salbei', '🌿', _o),
    Grundartikel('Kresse', '🌱', _o, ['gartenkresse']),
    Grundartikel('Kräuter', '🌿', _o, ['frische kräuter', 'kräutertopf', 'zitronenmelisse', 'estragon', 'kerbel', 'liebstöckel']),
    Grundartikel('Sprossen', '🌱', _o, ['sojasprossen', 'mungobohnensprossen', 'keimlinge']),
    Grundartikel('Suppengrün', '🥕', _o, ['suppengemüse', 'wurzelgemüse']),
    Grundartikel('Gemüse', '🥦', _o, ['frisches gemüse', 'wokgemüse', 'grillgemüse']),
    // ── Brot & Backwaren ──────────────────────────────────────────────────────
    Grundartikel('Brot', '🍞', _b, ['bauernbrot', 'landbrot', 'steinofenbrot', 'eiweißbrot']),
    Grundartikel('Vollkornbrot', '🍞', _b, ['körnerbrot', 'mehrkornbrot', 'sonnenblumenkernbrot']),
    Grundartikel('Mischbrot', '🍞', _b, ['graubrot', 'weizenmischbrot', 'roggenmischbrot']),
    Grundartikel('Roggenbrot', '🍞', _b, ['schwarzbrot']),
    Grundartikel('Dinkelbrot', '🍞', _b),
    Grundartikel('Weißbrot', '🍞', _b, ['kastenweißbrot', 'stuten', 'kastenstuten']),
    Grundartikel('Pumpernickel', '🍞', _b),
    Grundartikel('Glutenfreies Brot', '🍞', _b, ['glutenfrei']),
    Grundartikel('Toast', '🍞', _b, ['toastbrot', 'buttertoast', 'vollkorntoast']),
    Grundartikel('Sandwichtoast', '🥪', _b, ['sandwichbrot', 'amerikanischer toast']),
    Grundartikel('Toastbrötchen', '🥯', _b, ['toasties', 'english muffins']),
    Grundartikel('Brötchen', '🥖', _b, ['semmeln', 'semmel', 'schrippen', 'weckle', 'wecken', 'kaisersemmeln', 'körnerbrötchen', 'mehrkornbrötchen']),
    Grundartikel('Aufbackbrötchen', '🥖', _b, ['brötchen zum aufbacken', 'fertigbackbrötchen', 'sonntagsbrötchen']),
    Grundartikel('Milchbrötchen', '🥐', _b, ['rosinenbrötchen', 'schokobrötchen']),
    Grundartikel('Burgerbrötchen', '🍔', _b, ['hamburgerbrötchen', 'burger buns', 'buns']),
    Grundartikel('Hotdog-Brötchen', '🌭', _b, ['hot dog brötchen', 'hotdogbrötchen']),
    Grundartikel('Baguette', '🥖', _b, ['aufbackbaguette', 'flute']),
    Grundartikel('Kräuterbaguette', '🥖', _b, ['knoblauchbaguette', 'kräuterbutterbaguette']),
    Grundartikel('Ciabatta', '🥖', _b, ['ciabattabrot']),
    Grundartikel('Croissants', '🥐', _b, ['croissant', 'buttercroissant', 'hörnchen', 'kipferl', 'schokocroissant']),
    Grundartikel('Brezeln', '🥨', _b, ['brezel', 'laugenbrezel', 'brezn', 'breze']),
    Grundartikel('Laugengebäck', '🥨', _b, ['laugenbrötchen', 'laugenstangen', 'laugenstange']),
    Grundartikel('Bagels', '🥯', _b, ['bagel']),
    Grundartikel('Knäckebrot', '🍘', _b, ['wasa', 'filinchen']),
    Grundartikel('Reiswaffeln', '🍘', _b, ['maiswaffeln']),
    Grundartikel('Zwieback', '🍞', _b),
    Grundartikel('Wraps', '🌯', _b, ['tortillas', 'tortilla', 'tortillafladen', 'weizentortillas']),
    Grundartikel('Taco-Shells', '🌮', _b, ['tacos', 'taco shells', 'tacoschalen']),
    Grundartikel('Fladenbrot', '🫓', _b, ['pita', 'pitabrot', 'dönerbrot']),
    Grundartikel('Pinsa', '🍕', _b, ['pinsateig', 'focaccia']),
    Grundartikel('Pizzateig', '🍕', _b, ['pizzaboden']),
    Grundartikel('Flammkuchenteig', '🫓', _b, ['flammkuchenboden']),
    Grundartikel('Blätterteig', '🥐', _b, ['plunderteig']),
    Grundartikel('Kuchenteig', '🥧', _b, ['mürbeteig', 'hefeteig', 'quicheteig', 'strudelteig', 'plätzchenteig', 'croissantteig']),
    Grundartikel('Tortenboden', '🍰', _b, ['tortenböden', 'biskuitboden', 'obstboden', 'tortelettes']),
    Grundartikel('Kuchen', '🍰', _b, ['marmorkuchen', 'zitronenkuchen', 'blechkuchen', 'käsekuchen', 'streuselkuchen', 'rührkuchen', 'apfelkuchen', 'gugelhupf']),
    Grundartikel('Torte', '🎂', _b, ['geburtstagstorte', 'sahnetorte']),
    Grundartikel('Muffins', '🧁', _b, ['muffin', 'brownies', 'cupcakes']),
    Grundartikel('Donuts', '🍩', _b, ['donut']),
    Grundartikel('Berliner', '🍩', _b, ['krapfen', 'pfannkuchen berliner', 'kreppel']),
    Grundartikel('Süße Teilchen', '🥐', _b, ['teilchen', 'plunder', 'zimtschnecken', 'nussecken', 'franzbrötchen', 'puddingbrezel']),
    Grundartikel('Hefezopf', '🍞', _b, ['brioche', 'zopf', 'osterbrot', 'rosinenstuten']),
    Grundartikel('Löffelbiskuits', '🍪', _b, ['löffelbiskuit']),
    Grundartikel('Paniermehl', '🍞', _b, ['semmelbrösel']),
    Grundartikel('Croûtons', '🍞', _b, ['backerbsen']),
    // ── Molkerei & Eier ───────────────────────────────────────────────────────
    Grundartikel('Milch', '🥛', _m, ['vollmilch', 'h-milch', 'frischmilch', 'haltbare milch', 'weidemilch', 'heumilch']),
    Grundartikel('Fettarme Milch', '🥛', _m, ['milch fettarm', 'magermilch']),
    Grundartikel('Laktosefreie Milch', '🥛', _m, ['laktosefrei', 'minus l']),
    Grundartikel('Hafermilch', '🥛', _m, ['haferdrink', 'pflanzendrink', 'pflanzenmilch', 'oatly']),
    Grundartikel('Mandelmilch', '🥛', _m, ['mandeldrink']),
    Grundartikel('Sojamilch', '🥛', _m, ['sojadrink', 'reisdrink', 'reismilch', 'erbsendrink']),
    Grundartikel('Milchshake', '🥤', _m, ['milchmischgetränk', 'bananenmilch', 'erdbeermilch', 'vanillemilch', 'müllermilch']),
    Grundartikel('Kakaodrink', '🧋', _m, ['schokomilch', 'trinkkakao']),
    Grundartikel('Eiskaffee', '🧋', _m, ['kaffeedrink', 'latte macchiato becher']),
    Grundartikel('Butter', '🧈', _m, ['süßrahmbutter', 'markenbutter', 'sauerrahmbutter', 'weidebutter']),
    Grundartikel('Kräuterbutter', '🧈', _m, ['knoblauchbutter']),
    Grundartikel('Margarine', '🧈', _m, ['pflanzenmargarine', 'backmargarine', 'halbfettmargarine']),
    Grundartikel('Butterschmalz', '🧈', _m, ['bratfett', 'pflanzenfett', 'kokosfett']),
    Grundartikel('Schmalz', '🧈', _m, ['schweineschmalz', 'griebenschmalz', 'gänseschmalz']),
    Grundartikel('Eier', '🥚', _m, ['ei', 'freilandeier', 'bio eier', 'hühnereier']),
    Grundartikel('Gekochte Eier', '🥚', _m, ['bunte eier', 'brotzeiteier', 'ostereier']),
    Grundartikel('Käse', '🧀', _m, ['käsescheiben', 'scheibenkäse', 'käseaufschnitt', 'schnittkäse', 'käse am stück']),
    Grundartikel('Gouda', '🧀', _m, ['goudascheiben']),
    Grundartikel('Emmentaler', '🧀', _m, ['schweizer käse']),
    Grundartikel('Edamer', '🧀', _m),
    Grundartikel('Butterkäse', '🧀', _m),
    Grundartikel('Tilsiter', '🧀', _m, ['havarti']),
    Grundartikel('Maasdamer', '🧀', _m, ['leerdammer']),
    Grundartikel('Bergkäse', '🧀', _m, ['gruyère', 'appenzeller', 'greyerzer', 'comté']),
    Grundartikel('Cheddar', '🧀', _m, ['cheddarscheiben']),
    Grundartikel('Reibekäse', '🧀', _m, ['geriebener käse', 'streukäse', 'pizzakäse', 'käse gerieben', 'gratinkäse']),
    Grundartikel('Schmelzkäse', '🧀', _m, ['scheibletten', 'toastkäse', 'schmelzkäsescheiben', 'burgerkäse']),
    Grundartikel('Raclettekäse', '🫕', _m, ['raclette']),
    Grundartikel('Käsefondue', '🫕', _m, ['fondue']),
    Grundartikel('Grillkäse', '🧀', _m, ['ofenkäse', 'backcamembert', 'backkäse']),
    Grundartikel('Parmesan', '🧀', _m, ['grana padano', 'pecorino', 'parmigiano']),
    Grundartikel('Mozzarella', '🧀', _m, ['burrata', 'mozzarella kugel', 'büffelmozzarella']),
    Grundartikel('Feta', '🧀', _m, ['schafskäse', 'hirtenkäse', 'salatkäse', 'balkankäse']),
    Grundartikel('Frischkäse', '🧀', _m, ['philadelphia', 'kräuterfrischkäse', 'buko']),
    Grundartikel('Hüttenkäse', '🧀', _m, ['körniger frischkäse', 'cottage cheese']),
    Grundartikel('Mascarpone', '🧀', _m),
    Grundartikel('Ricotta', '🧀', _m),
    Grundartikel('Camembert', '🧀', _m, ['brie', 'weichkäse', 'limburger', 'romadur']),
    Grundartikel('Blauschimmelkäse', '🧀', _m, ['gorgonzola', 'roquefort', 'blauschimmel']),
    Grundartikel('Ziegenkäse', '🧀', _m, ['ziegenfrischkäse']),
    Grundartikel('Harzer Käse', '🧀', _m, ['handkäse', 'harzer']),
    Grundartikel('Obazda', '🧀', _m, ['obatzter']),
    Grundartikel('Veganer Käse', '🌱', _m, ['käseersatz']),
    Grundartikel('Quark', '🥣', _m, ['magerquark', 'speisequark', 'topfen', 'sahnequark', 'schichtkäse']),
    Grundartikel('Kräuterquark', '🌿', _m, ['tzatziki', 'zaziki', 'sour cream']),
    Grundartikel('Fruchtquark', '🍓', _m, ['fruchtzwerge', 'quarkspeise']),
    Grundartikel('Skyr', '🥣', _m),
    Grundartikel('Joghurt', '🥣', _m, ['naturjoghurt', 'jogurt', 'vanillejoghurt', 'bio joghurt']),
    Grundartikel('Griechischer Joghurt', '🥣', _m, ['sahnejoghurt', 'joghurt griechische art']),
    Grundartikel('Fruchtjoghurt', '🍓', _m, ['erdbeerjoghurt', 'kirschjoghurt']),
    Grundartikel('Trinkjoghurt', '🥛', _m, ['actimel', 'joghurtdrink', 'probiotischer drink']),
    Grundartikel('Veganer Joghurt', '🌱', _m, ['sojajoghurt', 'kokosjoghurt', 'haferjoghurt']),
    Grundartikel('Sahne', '🥛', _m, ['schlagsahne', 'obers', 'schlagobers', 'süße sahne', 'rahm']),
    Grundartikel('Kochsahne', '🥛', _m, ['cremefine', 'kochcreme', 'hafersahne', 'hafer cuisine', 'sojasahne']),
    Grundartikel('Sprühsahne', '🍦', _m, ['sahne aus der dose']),
    Grundartikel('Schmand', '🥛', _m),
    Grundartikel('Saure Sahne', '🥛', _m, ['sauerrahm']),
    Grundartikel('Crème fraîche', '🥛', _m, ['crème légère']),
    Grundartikel('Pudding', '🍮', _m, ['schokopudding', 'vanillepudding', 'puddingbecher', 'wackelpudding', 'götterspeise']),
    Grundartikel('Grießpudding', '🍮', _m, ['grießbrei becher']),
    Grundartikel('Dessert', '🍮', _m, ['mousse au chocolat', 'tiramisu', 'panna cotta', 'rote grütze', 'nachtisch']),
    Grundartikel('Milchreis', '🍮', _m, ['milchreis becher']),
    Grundartikel('Buttermilch', '🥛', _m, ['dickmilch', 'sauermilch']),
    Grundartikel('Kefir', '🥛', _m, ['ayran']),
    Grundartikel('Kaffeesahne', '🥛', _m, ['kondensmilch', 'kaffeeweißer', 'dosenmilch', 'kaffeemilch']),
    Grundartikel('Milchschnitte', '🍫', _m, ['kinder pingui', 'milchsnack']),
    // ── Fleisch allgemein und Rind ────────────────────────────────────────────
    Grundartikel('Fleisch', '🥩', _f, ['suppenknochen', 'markknochen', 'fleischpaket']),
    Grundartikel('Grillfleisch', '🍖', _f, ['grillplatte', 'grillteller', 'grillfackeln']),
    Grundartikel('Rindfleisch', '🥩', _f, ['rind', 'rindersuppenfleisch', 'kochfleisch']),
    Grundartikel('Hackfleisch', '🥩', _f, ['hack', 'gehacktes', 'gemischtes hack', 'hackfleisch gemischt', 'faschiertes', 'bratwurstbrät', 'brät']),
    Grundartikel('Rinderhack', '🥩', _f, ['rinderhackfleisch', 'rindergehacktes', 'beefsteakhack']),
    Grundartikel('Schweinehack', '🥩', _f, ['schweinehackfleisch', 'mett', 'hackepeter', 'thüringer mett']),
    Grundartikel('Tatar', '🥩', _f, ['tartar', 'schabefleisch']),
    Grundartikel('Steak', '🥩', _f, ['rindersteak', 'rindersteaks', 'hüftsteak', 'minutensteak', 't-bone-steak', 'flanksteak', 'flank steak']),
    Grundartikel('Rumpsteak', '🥩', _f, ['roastbeef', 'beiried']),
    Grundartikel('Entrecôte', '🥩', _f, ['ribeye', 'rib eye', 'ribeyesteak']),
    Grundartikel('Rinderfilet', '🥩', _f, ['filetsteak', 'rinderlende']),
    Grundartikel('Rinderhüfte', '🥩', _f, ['rinderkeule', 'rinderoberschale']),
    Grundartikel('Gulasch', '🍲', _f, ['rindergulasch', 'gulaschfleisch', 'schweinegulasch', 'gulasch gemischt']),
    Grundartikel('Rouladen', '🥩', _f, ['roulade', 'rinderrouladen', 'rinderroulade']),
    Grundartikel('Geschnetzeltes', '🥩', _f, ['schweinegeschnetzeltes', 'rindergeschnetzeltes', 'rinderstreifen', 'gyros', 'gyrosfleisch']),
    Grundartikel('Rinderbraten', '🍖', _f, ['schmorbraten', 'bratenfleisch', 'falsches filet', 'bürgermeisterstück', 'rinderschulter']),
    Grundartikel('Sauerbraten', '🍖', _f),
    Grundartikel('Tafelspitz', '🥩', _f),
    Grundartikel('Suppenfleisch', '🍲', _f, ['beinscheibe', 'beinscheiben', 'rinderbrust', 'brustkern', 'querrippe', 'ochsenbein', 'ochsenschwanz']),
    Grundartikel('Rinderbäckchen', '🥩', _f, ['ochsenbacken', 'schweinebäckchen']),
    Grundartikel('Kalbfleisch', '🥩', _f, ['kalb', 'kalbsschnitzel', 'kalbsbraten', 'kalbshaxe', 'ossobuco']),
    Grundartikel('Lammfleisch', '🍖', _f, ['lamm', 'lammkeule', 'lammkoteletts', 'lammfilet', 'lammrücken', 'lammlachse', 'hammelfleisch']),
    // ── Schwein ───────────────────────────────────────────────────────────────
    Grundartikel('Schweinefleisch', '🥩', _f, ['schwein', 'schweineschulter']),
    Grundartikel('Schnitzel', '🥩', _f, ['schweineschnitzel', 'schnitzelfleisch', 'wiener schnitzel', 'paniertes schnitzel', 'jägerschnitzel']),
    Grundartikel('Cordon bleu', '🥩', _f, ['cordon bleus']),
    Grundartikel('Kotelett', '🥩', _f, ['koteletts', 'schweinekotelett', 'stielkotelett']),
    Grundartikel('Nackensteak', '🥩', _f, ['nackensteaks', 'schweinesteak', 'schweinenackensteak', 'holzfällersteak', 'schweinerückensteak']),
    Grundartikel('Schweinefilet', '🥩', _f, ['schweinelende', 'lende', 'lendchen', 'schweinemedaillons']),
    Grundartikel('Schweinelachs', '🥩', _f, ['schweinelachse', 'lachsbraten', 'lummerbraten', 'lummer']),
    Grundartikel('Schweinebraten', '🍖', _f, ['krustenbraten', 'schweinenacken', 'nackenbraten', 'rollbraten', 'schweinsbraten', 'schulterbraten', 'braten']),
    Grundartikel('Spanferkel', '🍖', _f),
    Grundartikel('Schweinebauch', '🥓', _f, ['bauchfleisch', 'bauchspeck', 'bauchscheiben', 'grillbauch', 'wammerl']),
    Grundartikel('Spareribs', '🍖', _f, ['rippchen', 'schälrippchen', 'leiterchen', 'schweinerippchen', 'spare ribs']),
    Grundartikel('Pulled Pork', '🍖', _f, ['pulled beef', 'pulled chicken']),
    Grundartikel('Eisbein', '🍖', _f, ['haxe', 'schweinshaxe', 'schweinehaxe', 'grillhaxe', 'stelze', 'surhaxe']),
    Grundartikel('Kasseler', '🍖', _f, ['kassler', 'kasslerbraten', 'kasseler nacken', 'kasseler kotelett', 'selchkaree', 'rauchfleisch']),
    Grundartikel('Leber', '🥩', _f, ['rinderleber', 'schweineleber', 'kalbsleber', 'hähnchenleber', 'geflügelleber', 'putenleber']),
    Grundartikel('Innereien', '🥩', _f, ['nieren', 'hähnchenherzen', 'rinderzunge', 'kutteln', 'schweineohren', 'hühnermägen']),
    Grundartikel('Kaninchen', '🍖', _f, ['kaninchenfleisch', 'hase']),
    Grundartikel('Wildfleisch', '🦌', _f, ['wild', 'reh', 'hirsch', 'wildschwein', 'wildgulasch', 'rehrücken', 'hirschgulasch', 'rehkeule']),
    // ── Geflügel ──────────────────────────────────────────────────────────────
    Grundartikel('Hähnchen', '🍗', _f, ['hühnchen', 'huhn', 'hähnchenfleisch', 'hendl', 'chicken', 'ganzes hähnchen', 'brathähnchen', 'grillhähnchen', 'poulet']),
    Grundartikel('Hähnchenbrust', '🍗', _f, ['hähnchenbrustfilet', 'hühnerbrust', 'hähnchenfilet', 'hähnchenschnitzel', 'hähnchen-innenfilet', 'hähnchengeschnetzeltes']),
    Grundartikel('Hähnchenschenkel', '🍗', _f, ['hähnchenkeule', 'hähnchenkeulen', 'hähnchenunterkeule', 'hühnerschenkel', 'drumsticks']),
    Grundartikel('Hähnchenflügel', '🍗', _f, ['chicken wings', 'wings', 'chickenwings']),
    Grundartikel('Chicken Nuggets', '🍗', _f, ['nuggets', 'hähnchennuggets', 'backhendl']),
    Grundartikel('Suppenhuhn', '🍗', _f, ['suppenhühner', 'hühnerklein']),
    Grundartikel('Putenfleisch', '🍗', _f, ['pute', 'putenbraten', 'truthahn', 'putenkeule', 'putenoberkeule']),
    Grundartikel('Putenbrust', '🍗', _f, ['putenbrustfilet', 'putenfilet']),
    Grundartikel('Putenschnitzel', '🍗', _f, ['putensteak', 'putengeschnetzeltes', 'truthahnschnitzel']),
    Grundartikel('Ente', '🦆', _f, ['entenbrust', 'entenkeule', 'entenkeulen', 'barbarie-ente', 'barbarieente', 'flugente']),
    Grundartikel('Gans', '🦆', _f, ['gänsebrust', 'gänsekeule', 'gänsekeulen', 'weihnachtsgans', 'martinsgans', 'gänse']),
    Grundartikel('Geflügel', '🍗', _f, ['wachteln', 'perlhuhn']),
    // ── Zubereitetes Fleisch ──────────────────────────────────────────────────
    Grundartikel('Frikadellen', '🍔', _f, ['frikadelle', 'buletten', 'bulette', 'fleischpflanzerl', 'fleischküchle', 'fleischlaberl', 'klopse', 'königsberger klopse', 'fleischbällchen', 'hackbällchen', 'köttbullar']),
    Grundartikel('Burger-Patties', '🍔', _f, ['burgerpatties', 'burger patties', 'patties', 'hamburger', 'burger', 'burgerfleisch']),
    Grundartikel('Cevapcici', '🍖', _f, ['köfte']),
    Grundartikel('Hackbraten', '🍖', _f, ['falscher hase']),
    Grundartikel('Schaschlik', '🍢', _f, ['fleischspieße', 'grillspieße', 'hähnchenspieße', 'spieße', 'schaschlikspieße']),
    Grundartikel('Dönerfleisch', '🥙', _f, ['döner', 'kebab', 'hähnchendöner', 'kebap']),
    Grundartikel('Leberkäse', '🍖', _f, ['fleischkäse', 'leberkäs', 'backleberkäse']),
    Grundartikel('Leberknödel', '🍲', _f, ['leberspätzle', 'markklößchen', 'fleischklößchen', 'grießklößchen', 'suppenklößchen', 'suppeneinlage']),
    // ── Wurst & Schinken ──────────────────────────────────────────────────────
    Grundartikel('Aufschnitt', '🥪', _f, ['wurst', 'wurstaufschnitt', 'geflügelwurst', 'putenaufschnitt', 'wurstwaren']),
    Grundartikel('Würstchen', '🌭', _f, ['wiener', 'wiener würstchen', 'frankfurter', 'saitenwürstchen', 'cocktailwürstchen', 'hotdog-würstchen', 'geflügelwürstchen']),
    Grundartikel('Bockwurst', '🌭', _f, ['bockwürste', 'knackwurst', 'knacker', 'regensburger', 'debreziner']),
    Grundartikel('Bratwurst', '🌭', _f, ['bratwürste', 'rostbratwurst', 'grillwurst', 'grillwürstchen', 'thüringer', 'merguez', 'salsiccia', 'bratwurstschnecke']),
    Grundartikel('Nürnberger Rostbratwürstchen', '🌭', _f, ['nürnberger', 'rostbratwürstchen', 'nürnberger würstchen']),
    Grundartikel('Currywurst', '🌭', _f),
    Grundartikel('Weißwurst', '🌭', _f, ['weißwürste', 'wollwurst']),
    Grundartikel('Fleischwurst', '🥪', _f, ['lyoner', 'schinkenwurst', 'stadtwurst', 'gelbwurst', 'kinderwurst']),
    Grundartikel('Mortadella', '🥪', _f, ['bierschinken', 'jagdwurst', 'bierwurst', 'krakauer aufschnitt']),
    Grundartikel('Krakauer', '🌭', _f, ['käsekrainer', 'käsegriller', 'polnische', 'brühpolnische']),
    Grundartikel('Salami', '🍕', _f, ['cervelatwurst', 'schlackwurst', 'plockwurst', 'salamischeiben', 'salamiaufschnitt']),
    Grundartikel('Chorizo', '🌶️', _f, ['pepperoniwurst', 'peperonisalami']),
    Grundartikel('Minisalami', '🥓', _f, ['salamisticks', 'bifi', 'landjäger', 'cabanossi', 'kaminwurzen', 'pfefferbeißer', 'wurstsnack', 'beef jerky', 'trockenfleisch']),
    Grundartikel('Mettwurst', '🥪', _f, ['mettenden', 'mettwürstchen', 'zwiebelmettwurst', 'streichmettwurst', 'ahle wurst']),
    Grundartikel('Teewurst', '🥪', _f),
    Grundartikel('Leberwurst', '🥪', _f, ['leberwürste', 'geflügelleberwurst', 'pfälzer leberwurst', 'kalbsleberwurst']),
    Grundartikel('Blutwurst', '🥪', _f, ['rotwurst', 'blunze', 'blunzn', 'grützwurst', 'zungenwurst']),
    Grundartikel('Pastete', '🥪', _f, ['leberpastete', 'rillettes']),
    Grundartikel('Sülze', '🥪', _f, ['presskopf', 'schwartenmagen', 'corned beef', 'presswurst', 'aspik']),
    Grundartikel('Schinken', '🥓', _f, ['kochschinken', 'schinkenscheiben', 'gekochter schinken', 'putenschinken', 'putenbrustaufschnitt', 'hähnchenbrustaufschnitt', 'schwarzwälder schinken', 'katenschinken', 'rohschinken', 'lachsschinken']),
    Grundartikel('Parmaschinken', '🥓', _f, ['serrano', 'serranoschinken', 'prosciutto', 'iberico', 'coppa', 'bresaola', 'bündnerfleisch', 'pancetta', 'pastrami']),
    Grundartikel('Speck', '🥓', _f, ['speckwürfel', 'schinkenwürfel', 'schinkenspeck', 'räucherspeck', 'katenspeck', 'südtiroler speck', 'geräuchertes']),
    Grundartikel('Bacon', '🥓', _f, ['frühstücksspeck', 'baconscheiben']),
    // ── Fisch ─────────────────────────────────────────────────────────────────
    Grundartikel('Fisch', '🐟', _f, ['fischfilet', 'frischer fisch', 'tilapia', 'pangasius', 'seehecht']),
    Grundartikel('Lachs', '🐟', _f, ['lachsfilet', 'lachssteak', 'wildlachs']),
    Grundartikel('Räucherlachs', '🐟', _f, ['graved lachs', 'stremellachs', 'geräucherter lachs', 'lachsscheiben']),
    Grundartikel('Seelachs', '🐟', _f, ['alaska-seelachs', 'seelachsfilet', 'schellfisch']),
    Grundartikel('Kabeljau', '🐟', _f, ['kabeljaufilet', 'dorsch', 'skrei']),
    Grundartikel('Rotbarsch', '🐟', _f, ['rotbarschfilet', 'zander', 'zanderfilet', 'viktoriabarsch', 'welsfilet']),
    Grundartikel('Forelle', '🐟', _f, ['forellenfilet', 'räucherforelle', 'saibling']),
    Grundartikel('Scholle', '🐟', _f, ['schollenfilet', 'seezunge', 'heilbutt']),
    Grundartikel('Dorade', '🐟', _f, ['doraden', 'wolfsbarsch']),
    Grundartikel('Karpfen', '🐟', _f),
    Grundartikel('Makrele', '🐟', _f, ['makrelen', 'räuchermakrele', 'makrelenfilet', 'bückling', 'räucherfisch', 'schillerlocken', 'räucheraal']),
    Grundartikel('Hering', '🐟', _f, ['heringe', 'bismarckhering', 'bratheringe', 'brathering', 'heringsfilet']),
    Grundartikel('Matjes', '🐟', _f, ['matjesfilet', 'matjesfilets', 'rollmops', 'rollmöpse']),
    Grundartikel('Garnelen', '🦐', _f, ['garnele', 'shrimps', 'krabben', 'scampi', 'riesengarnelen', 'nordseekrabben', 'prawns']),
    Grundartikel('Meeresfrüchte', '🦑', _f, ['frutti di mare']),
    Grundartikel('Tintenfisch', '🦑', _f, ['calamari', 'calamares', 'tintenfischringe', 'oktopus', 'pulpo']),
    Grundartikel('Muscheln', '🦪', _f, ['miesmuscheln', 'jakobsmuscheln', 'austern']),
    Grundartikel('Surimi', '🦀', _f, ['krebsfleisch', 'flusskrebse', 'hummer']),
    Grundartikel('Kaviar', '🐟', _f, ['fischrogen']),
    Grundartikel('Sushi', '🍣', _f),
    Grundartikel('Thunfisch', '🐟', _v, ['thunfischdose', 'thunfisch dose']),
    Grundartikel('Fischkonserven', '🐟', _v, ['sardinen', 'ölsardinen', 'heringsdose', 'hering in tomatensauce', 'makrele dose']),
    Grundartikel('Sardellen', '🐟', _v, ['anchovis', 'sardellenfilets', 'sardellenpaste']),
    // ── Veggie ────────────────────────────────────────────────────────────────
    Grundartikel('Tofu', '🧊', _f, ['naturtofu', 'seidentofu']),
    Grundartikel('Räuchertofu', '🧊', _f),
    Grundartikel('Veggie-Hack', '🌱', _f, ['veganes hack', 'vegetarisches hack', 'sojahack', 'sojagranulat', 'sojaschnetzel']),
    Grundartikel('Veganer Aufschnitt', '🌱', _f, ['vegane wurst', 'vegetarische wurst', 'vegane salami', 'veggie wurst']),
    Grundartikel('Vegane Würstchen', '🌱', _f, ['vegane bratwurst', 'veggie bratwurst', 'vegetarische würstchen']),
    Grundartikel('Veggie-Burger', '🌱', _f, ['veggie burger', 'vegane burger', 'gemüsebratlinge', 'bratlinge', 'gemüsefrikadellen']),
    Grundartikel('Veganes Schnitzel', '🌱', _f, ['vegane nuggets', 'veggie schnitzel', 'vegetarisches schnitzel', 'vegane schnitzel']),
    Grundartikel('Fleischersatz', '🌱', _f, ['seitan', 'tempeh', 'veganes gyros', 'veganes geschnetzeltes']),
    Grundartikel('Falafel', '🧆', _f),
    // ── Feinkost gekühlt ──────────────────────────────────────────────────────
    Grundartikel('Fleischsalat', '🥗', _f, ['wurstsalat', 'geflügelsalat']),
    Grundartikel('Kartoffelsalat', '🥗', _f),
    Grundartikel('Nudelsalat', '🥗', _f),
    Grundartikel('Krautsalat', '🥗', _f, ['coleslaw', 'farmersalat']),
    Grundartikel('Eiersalat', '🥗', _f),
    Grundartikel('Heringssalat', '🥗', _f, ['matjessalat', 'krabbensalat', 'thunfischsalat']),
    Grundartikel('Feinkostsalat', '🥗', _f, ['feinkost', 'budapester salat', 'fertigsalat', 'salatschale']),
    Grundartikel('Antipasti', '🫒', _f, ['gefüllte peperoni', 'eingelegte antipasti', 'getrocknete tomaten in öl']),
    Grundartikel('Dips', '🥣', _f, ['dip', 'kräuterdip', 'knoblauchdip']),
    Grundartikel('Hummus', '🫘', _f),
    // ── Tiefkühl ──────────────────────────────────────────────────────────────
    Grundartikel('Pizza', '🍕', _t, ['tiefkühlpizza', 'tk-pizza', 'tk pizza', 'salamipizza', 'pizza margherita', 'minipizza']),
    Grundartikel('Flammkuchen', '🫓', _t, ['flammkuchen tk']),
    Grundartikel('Pizzasnacks', '🍕', _t, ['pizzabrötchen', 'piccolinis', 'pizzataschen', 'calzone']),
    Grundartikel('Pommes', '🍟', _t, ['pommes frites', 'fritten', 'backofenpommes', 'süßkartoffelpommes']),
    Grundartikel('Kroketten', '🍟', _t, ['krokette', 'herzoginkartoffeln']),
    Grundartikel('Rösti', '🥔', _t, ['röstiecken', 'rösti ecken', 'hash browns']),
    Grundartikel('Kartoffelecken', '🍟', _t, ['wedges', 'potato wedges', 'kartoffelspalten', 'country potatoes']),
    Grundartikel('Kartoffelpuffer', '🥔', _t, ['reibekuchen', 'reiberdatschi', 'reibekuchenteig', 'kartoffelpuffer tk']),
    Grundartikel('Bratkartoffeln', '🥔', _t),
    Grundartikel('Kartoffelgratin', '🥔', _t, ['gratin', 'kartoffelauflauf']),
    Grundartikel('Fischstäbchen', '🐟', _t, ['backfisch', 'backfischstäbchen']),
    Grundartikel('Schlemmerfilet', '🐟', _t, ['fischgratin', 'bordelaise']),
    Grundartikel('Fischfrikadellen', '🐟', _t, ['fischburger', 'fischfrikadelle']),
    Grundartikel('Tiefkühlgemüse', '🥦', _t, ['tk-gemüse', 'tk gemüse', 'erbsen tk', 'buttergemüse', 'gemüsepfanne', 'pfannengemüse', 'kaisergemüse', 'tk-erbsen', 'tk-brokkoli']),
    Grundartikel('Rahmspinat', '🥬', _t, ['tk-spinat', 'spinat tk', 'blubb']),
    Grundartikel('Beeren TK', '🫐', _t, ['tk-beeren', 'tiefkühlbeeren', 'tk obst', 'gefrorene beeren', 'tk-himbeeren']),
    Grundartikel('Kräuter TK', '🌿', _t, ['tk-kräuter', '8 kräuter']),
    Grundartikel('Eis', '🍦', _t, ['speiseeis', 'eiscreme', 'vanilleeis', 'schokoeis', 'eisbecher', 'sorbet']),
    Grundartikel('Eis am Stiel', '🍦', _t, ['magnum', 'stieleis', 'wassereis', 'eis in der waffel', 'cornetto']),
    Grundartikel('Eiswürfel', '🧊', _t, ['crushed ice']),
    Grundartikel('Fertiggericht', '🍱', _t, ['tiefkühlgericht', 'mikrowellengericht', 'nasi goreng', 'bami goreng', 'paella', 'asiapfanne', 'fertigessen']),
    Grundartikel('Lasagne', 'nudel:lasagne', _t, ['cannelloni']),
    Grundartikel('Frühlingsrollen', '🥟', _t, ['frühlingsrolle', 'minifrühlingsrollen']),
    Grundartikel('Teigtaschen', '🥟', _t, ['piroggen', 'empanadas']),
    Grundartikel('Tiefkühlkuchen', '🍰', _t, ['tiefkühltorte', 'tk-kuchen', 'windbeutel', 'eclairs']),
    Grundartikel('Apfelstrudel', '🥧', _t, ['strudel']),
    Grundartikel('Dampfnudeln', '🥟', _t, ['germknödel', 'buchteln', 'zwetschgenknödel', 'marillenknödel', 'rohrnudeln']),
    Grundartikel('Kaiserschmarrn', '🥞', _t),
    Grundartikel('Baguettes TK', '🥖', _t, ['ofenbaguette', 'pizzabaguette', 'tk-baguette']),
    Grundartikel('Tiefkühlbrötchen', '🥖', _t, ['tk-brötchen', 'tk brötchen']),
    // ── Klöße & frische Teigwaren ─────────────────────────────────────────────
    Grundartikel('Klöße', '🥔', _v, ['kloß', 'knödel', 'kartoffelklöße', 'kartoffelknödel', 'rohe klöße', 'kloßpulver', 'knödel im kochbeutel', 'kochbeutelklöße', 'thüringer klöße', 'miniknödel', 'böhmische knödel']),
    Grundartikel('Kloßteig', '🥔', _v, ['knödelteig', 'kloßmasse', 'kartoffelteig']),
    Grundartikel('Semmelknödel', '🥔', _v, ['brezenknödel', 'serviettenknödel', 'speckknödel', 'spinatknödel']),
    Grundartikel('Kartoffelpüree', '🥔', _v, ['püree', 'kartoffelpüreepulver', 'kartoffelbrei', 'stampfkartoffeln', 'kartoffelstock']),
    Grundartikel('Gnocchi', '🥟', _v),
    Grundartikel('Schupfnudeln', '🥟', _v, ['fingernudeln']),
    Grundartikel('Spätzle', 'nudel:spaetzle', _v, ['knöpfle', 'eierspätzle', 'käsespätzle']),
    Grundartikel('Maultaschen', '🥟', _v, ['maultasche']),
    Grundartikel('Tortellini', '🥟', _v, ['tortelloni', 'frische pasta', 'cappelletti']),
    Grundartikel('Ravioli', '🥟', _v, ['ravioli dose']),
    // ── Nudeln, Reis, Getreide ────────────────────────────────────────────────
    Grundartikel('Nudeln', 'nudel:nudeln', _v, ['pasta', 'eiernudeln', 'teigwaren', 'vollkornnudeln', 'bandnudeln', 'rigatoni', 'linguine', 'schmetterlingsnudeln', 'spiralnudeln', 'dinkelnudeln']),
    Grundartikel('Spaghetti', '🍝', _v, ['spagetti', 'spaghettini', 'capellini']),
    Grundartikel('Penne', 'nudel:penne', _v),
    Grundartikel('Fusilli', 'nudel:fusilli', _v),
    Grundartikel('Makkaroni', 'nudel:makkaroni', _v, ['maccheroni', 'hörnchennudeln', 'röhrennudeln']),
    Grundartikel('Farfalle', 'nudel:farfalle', _v),
    Grundartikel('Tagliatelle', 'nudel:bandnudeln', _v, ['pappardelle']),
    Grundartikel('Lasagneplatten', 'nudel:lasagne', _v, ['lasagneblätter', 'lasagnenudeln']),
    Grundartikel('Suppennudeln', '🍜', _v, ['buchstabennudeln', 'fadennudeln', 'sternchennudeln']),
    Grundartikel('Kritharaki', 'nudel:nudeln', _v, ['orzo', 'reisförmige nudeln']),
    Grundartikel('Mie-Nudeln', '🍜', _v, ['asianudeln', 'wok-nudeln', 'woknudeln', 'mienudeln']),
    Grundartikel('Linsennudeln', 'nudel:fusilli', _v, ['kichererbsennudeln', 'glutenfreie nudeln', 'proteinnudeln']),
    Grundartikel('Reis', '🍚', _v, ['langkornreis', 'kochbeutelreis', 'naturreis', 'parboiled reis', 'wildreis', 'expressreis', 'rundkornreis']),
    Grundartikel('Basmatireis', '🍚', _v, ['basmati']),
    Grundartikel('Jasminreis', '🍚', _v, ['duftreis']),
    Grundartikel('Risottoreis', '🍚', _v, ['risotto', 'arborio']),
    Grundartikel('Milchreis (trocken)', '🍚', _v, ['milchreiskörner']),
    Grundartikel('Couscous', '🍚', _v, ['cous cous']),
    Grundartikel('Bulgur', '🌾', _v),
    Grundartikel('Quinoa', '🌾', _v),
    Grundartikel('Hirse', '🌾', _v, ['speisehirse', 'buchweizenflocken']),
    Grundartikel('Polenta', '🌽', _v, ['maisgrieß', 'sterz']),
    Grundartikel('Grieß', '🌾', _v, ['weichweizengrieß', 'hartweizengrieß', 'dinkelgrieß']),
    Grundartikel('Graupen', '🌾', _v, ['perlgraupen', 'rollgerstl']),
    Grundartikel('Haferflocken', '🥣', _v, ['hafer', 'zarte haferflocken', 'kernige haferflocken', 'schmelzflocken', 'dinkelflocken']),
    Grundartikel('Porridge', '🥣', _v, ['oatmeal', 'haferbrei']),
    Grundartikel('Haferkleie', '🥣', _v, ['weizenkleie', 'dinkelkleie', 'kleie']),
    Grundartikel('Müsli', '🥣', _v, ['früchtemüsli', 'schokomüsli']),
    Grundartikel('Knuspermüsli', '🥣', _v, ['granola', 'crunchy müsli', 'crunchy']),
    Grundartikel('Cornflakes', '🥣', _v, ['frühstücksflocken', 'cerealien', 'cereals', 'flakes', 'smacks', 'cini minis', 'choco pops']),
    // ── Konserven, Hülsenfrüchte ──────────────────────────────────────────────
    Grundartikel('Linsen', '🫘', _v, ['tellerlinsen', 'belugalinsen', 'berglinsen']),
    Grundartikel('Rote Linsen', '🫘', _v),
    Grundartikel('Kichererbsen', '🫘', _v, ['kichererbsen dose']),
    Grundartikel('Kidneybohnen', '🫘', _v, ['kidneybohnen dose']),
    Grundartikel('Weiße Bohnen', '🫘', _v, ['weiße riesenbohnen', 'trockenbohnen', 'schwarze bohnen']),
    Grundartikel('Baked Beans', '🥫', _v, ['bohnen in tomatensauce', 'chili-bohnen']),
    Grundartikel('Mais (Dose)', '🌽', _v, ['dosenmais', 'gemüsemais']),
    Grundartikel('Erbsen (Dose)', '🫛', _v, ['erbsen und möhren', 'leipziger allerlei']),
    Grundartikel('Dosentomaten', '🥫', _v, ['gehackte tomaten', 'pizzatomaten', 'geschälte tomaten', 'stückige tomaten', 'tomatenstücke']),
    Grundartikel('Passierte Tomaten', '🥫', _v, ['passata', 'tomatenpassata']),
    Grundartikel('Tomatenmark', '🍅', _v),
    Grundartikel('Getrocknete Tomaten', '🍅', _v, ['trockentomaten']),
    Grundartikel('Konserven', '🥫', _v, ['dosen', 'gemüsekonserven', 'champignons dose', 'pilze dose']),
    Grundartikel('Obstkonserven', '🥫', _v, ['dosenobst', 'ananas dose', 'pfirsiche dose', 'fruchtcocktail']),
    Grundartikel('Schattenmorellen', '🍒', _v, ['sauerkirschen glas', 'kirschen glas']),
    Grundartikel('Apfelmus', '🍎', _v, ['apfelmark', 'apfelkompott', 'kompott']),
    Grundartikel('Sauerkraut', '🥬', _v, ['weinsauerkraut', 'mildessa']),
    Grundartikel('Rotkohl (Glas)', '🥬', _v, ['apfelrotkohl glas']),
    Grundartikel('Gewürzgurken', '🥒', _v, ['essiggurken', 'cornichons', 'saure gurken', 'senfgurken', 'spreewälder gurken', 'gurkenglas', 'dänischer gurkensalat', 'burgergurken']),
    Grundartikel('Oliven', '🫒', _v, ['grüne oliven', 'schwarze oliven']),
    Grundartikel('Kapern', '🫒', _v),
    Grundartikel('Peperoni (Glas)', '🌶️', _v, ['peperoni', 'eingelegte peperoni', 'pfefferonen']),
    Grundartikel('Silberzwiebeln', '🧅', _v, ['mixed pickles', 'perlzwiebeln', 'eingelegtes gemüse']),
    Grundartikel('Eintopf', '🍲', _v, ['linseneintopf', 'erbseneintopf', 'linsensuppe', 'gulaschsuppe', 'chili con carne', 'erbsensuppe']),
    Grundartikel('Suppe', '🍲', _v, ['tütensuppe', 'nudelsuppe', 'fertigsuppe', 'tomatensuppe', 'kartoffelsuppe', 'hühnersuppe', 'zwiebelsuppe', 'spargelsuppe']),
    Grundartikel('Instantnudeln', '🍜', _v, ['ramen', 'instantsuppe', 'yum yum', 'instant nudeln', '5-minuten-terrine', 'fertignudeln']),
    Grundartikel('Kokosmilch', '🥥', _v, ['kokoscreme']),
    // ── Saucen, Öl, Aufstrich ─────────────────────────────────────────────────
    Grundartikel('Öl', '🫒', _v, ['speiseöl', 'bratöl', 'pflanzenöl', 'frittieröl', 'frittierfett']),
    Grundartikel('Olivenöl', '🫒', _v),
    Grundartikel('Sonnenblumenöl', '🌻', _v),
    Grundartikel('Rapsöl', '🌼', _v),
    Grundartikel('Kokosöl', '🥥', _v),
    Grundartikel('Sesamöl', '🌰', _v, ['walnussöl', 'leinöl', 'kürbiskernöl', 'trüffelöl', 'erdnussöl', 'traubenkernöl']),
    Grundartikel('Essig', '🍶', _v, ['weinessig', 'weißweinessig', 'kräuteressig', 'branntweinessig', 'rotweinessig', 'tafelessig', 'reisessig']),
    Grundartikel('Balsamico', '🍶', _v, ['balsamicoessig', 'balsamicocreme', 'crema di balsamico']),
    Grundartikel('Apfelessig', '🍎', _v),
    Grundartikel('Essigessenz', '🍶', _v),
    Grundartikel('Senf', '🌭', _v, ['mittelscharfer senf', 'dijonsenf', 'süßer senf', 'scharfer senf']),
    Grundartikel('Ketchup', '🍅', _v, ['tomatenketchup', 'curryketchup']),
    Grundartikel('Mayonnaise', '🥚', _v, ['mayo', 'salatmayonnaise', 'miracel whip', 'salatcreme']),
    Grundartikel('Remoulade', '🥣', _v, ['aioli', 'cocktailsauce', 'burgersauce']),
    Grundartikel('Currysauce', '🍛', _v, ['currysoße']),
    Grundartikel('Grillsauce', '🍖', _v, ['bbq sauce', 'barbecuesauce', 'bbq-sauce', 'knoblauchsauce', 'grillsoßen', 'schaschliksauce', 'zigeunersauce', 'steaksauce']),
    Grundartikel('Sojasauce', '🍶', _v, ['sojasoße', 'teriyaki', 'teriyakisauce']),
    Grundartikel('Chilisauce', '🌶️', _v, ['sriracha', 'tabasco', 'sweet chili sauce', 'süß-saure sauce', 'scharfe sauce']),
    Grundartikel('Salsa', '🌶️', _v, ['salsasauce', 'tacosauce', 'guacamole', 'käsedip']),
    Grundartikel('Worcestersauce', '🍶', _v, ['worcester sauce']),
    Grundartikel('Salatdressing', '🥗', _v, ['dressing', 'salatsauce', 'salatkräuter', 'salatfix', 'joghurtdressing', 'vinaigrette']),
    Grundartikel('Pesto', '🌿', _v, ['pesto rosso', 'pesto genovese', 'grünes pesto', 'rotes pesto']),
    Grundartikel('Nudelsauce', '🥫', _v, ['pastasauce', 'bolognese', 'arrabbiata', 'tomatensauce', 'carbonara', 'spaghettisauce', 'tomatensoße', 'lasagnesauce']),
    Grundartikel('Bratensauce', '🍲', _v, ['bratensoße', 'soße', 'sauce', 'jägersauce', 'rahmsauce', 'pfeffersauce', 'bratensaft', 'soßenpulver']),
    Grundartikel('Sauce Hollandaise', '🥣', _v, ['hollandaise', 'sauce béarnaise']),
    Grundartikel('Fix-Produkte', '🥘', _v, ['fixprodukte', 'maggi fix', 'knorr fix', 'würzmischung', 'fix für']),
    Grundartikel('Marmelade', '🍓', _v, ['konfitüre', 'gelee', 'fruchtaufstrich', 'erdbeermarmelade']),
    Grundartikel('Pflaumenmus', '🫙', _v, ['powidl', 'zwetschgenmus']),
    Grundartikel('Honig', '🍯', _v, ['blütenhonig', 'waldhonig']),
    Grundartikel('Sirup', '🍯', _v, ['ahornsirup', 'agavendicksaft', 'zuckerrübensirup', 'rübenkraut', 'dattelsirup']),
    Grundartikel('Nutella', '🍫', _v, ['nussnougatcreme', 'schokocreme', 'nougatcreme', 'nuss-nougat-creme', 'schokoaufstrich']),
    Grundartikel('Erdnussbutter', '🥜', _v, ['erdnusscreme', 'peanutbutter', 'erdnussmus']),
    Grundartikel('Nussmus', '🥜', _v, ['mandelmus', 'cashewmus', 'tahini', 'tahin', 'sesammus', 'pistaziencreme']),
    Grundartikel('Brotaufstrich', '🥪', _v, ['aufstrich', 'veganer aufstrich', 'gemüseaufstrich', 'bruschetta-aufstrich']),
    Grundartikel('Nüsse', '🥜', _v, ['nussmischung', 'nussmix', 'pekannüsse', 'paranüsse', 'macadamia', 'haselnusskerne']),
    Grundartikel('Walnüsse', '🌰', _v, ['walnusskerne', 'walnuss']),
    Grundartikel('Haselnüsse', '🌰', _v, ['haselnuss']),
    Grundartikel('Mandeln', '🌰', _v, ['mandelkerne', 'mandel']),
    Grundartikel('Cashewkerne', '🥜', _v, ['cashews', 'cashewnüsse', 'cashew']),
    Grundartikel('Pistazien', '🥜', _v, ['pistazie']),
    Grundartikel('Pinienkerne', '🌰', _v),
    Grundartikel('Kürbiskerne', '🎃', _v),
    Grundartikel('Sonnenblumenkerne', '🌻', _v),
    Grundartikel('Leinsamen', '🌾', _v, ['chiasamen', 'flohsamenschalen', 'flohsamen', 'hanfsamen']),
    Grundartikel('Sesam', '🌾', _v),
    Grundartikel('Rosinen', '🍇', _v, ['sultaninen', 'weinbeeren', 'korinthen', 'weinberl']),
    Grundartikel('Trockenfrüchte', '🍇', _v, ['trockenobst', 'getrocknete aprikosen', 'trockenpflaumen', 'getrocknete feigen', 'bananenchips', 'apfelringe', 'getrocknete cranberries']),
    // ── Gewürze & Backen ──────────────────────────────────────────────────────
    Grundartikel('Mehl', '🌾', _w, ['weizenmehl', 'type 405', 'vollkornmehl', 'brotbackmischung', 'pizzamehl', 'roggenmehl', 'mandelmehl']),
    Grundartikel('Dinkelmehl', '🌾', _w),
    Grundartikel('Speisestärke', '🌽', _w, ['stärke', 'maisstärke', 'mondamin', 'kartoffelstärke']),
    Grundartikel('Soßenbinder', '🥣', _w, ['mehlschwitze']),
    Grundartikel('Zucker', '🧂', _w, ['haushaltszucker', 'würfelzucker', 'kandis', 'zuckerwürfel']),
    Grundartikel('Brauner Zucker', '🧂', _w, ['rohrzucker', 'rohrohrzucker']),
    Grundartikel('Puderzucker', '🧂', _w, ['staubzucker']),
    Grundartikel('Vanillezucker', '🧁', _w, ['vanillinzucker', 'vanilleschoten', 'vanilleextrakt', 'vanille', 'vanillearoma', 'backaroma']),
    Grundartikel('Gelierzucker', '🍓', _w),
    Grundartikel('Süßstoff', '🧂', _w, ['stevia', 'xylit', 'erythrit', 'birkenzucker', 'süßungsmittel', 'traubenzucker']),
    Grundartikel('Backpulver', '🧁', _w, ['natron', 'speisenatron', 'kaisernatron']),
    Grundartikel('Hefe', '🍞', _w, ['trockenhefe', 'frischhefe', 'backhefe', 'germ']),
    Grundartikel('Gelatine', '🧁', _w, ['agar-agar', 'agartine', 'blattgelatine', 'sofortgelatine']),
    Grundartikel('Sahnesteif', '🧁', _w, ['sahnefestiger']),
    Grundartikel('Tortenguss', '🍓', _w),
    Grundartikel('Puddingpulver', '🍮', _w),
    Grundartikel('Backmischung', '🧁', _w, ['kuchenbackmischung', 'backmischungen', 'pfannkuchenmischung']),
    Grundartikel('Pfannkuchen', '🥞', _w, ['pancakes', 'eierkuchen', 'crêpes', 'palatschinken']),
    Grundartikel('Kuvertüre', '🍫', _w, ['backschokolade', 'blockschokolade', 'schokotropfen', 'schokoraspel', 'kuchenglasur', 'schokoglasur']),
    Grundartikel('Schokostreusel', '🧁', _w, ['streusel', 'zuckerstreusel', 'zuckerschrift', 'tortendeko', 'kuchendeko', 'dekorstreusel']),
    Grundartikel('Backkakao', '🍫', _w, ['back-kakao']),
    Grundartikel('Marzipan', '🍬', _w, ['marzipanrohmasse', 'nougat']),
    Grundartikel('Gemahlene Mandeln', '🌰', _w, ['mandelblättchen', 'gehackte mandeln', 'gemahlene haselnüsse', 'gehackte haselnüsse', 'mandelstifte']),
    Grundartikel('Kokosraspel', '🥥', _w, ['kokosflocken']),
    Grundartikel('Mohn', '🌾', _w, ['mohnback', 'blaumohn']),
    Grundartikel('Zitronat', '🍋', _w, ['orangeat', 'zitronenschale', 'orangenschale', 'belegkirschen']),
    Grundartikel('Zitronensaft', '🍋', _w, ['zitronensaftkonzentrat', 'limettensaft']),
    Grundartikel('Backoblaten', '⚪', _w, ['oblaten']),
    Grundartikel('Salz', '🧂', _w, ['meersalz', 'jodsalz', 'speisesalz', 'kräutersalz']),
    Grundartikel('Pfeffer', '🧂', _w, ['pfefferkörner', 'schwarzer pfeffer', 'weißer pfeffer', 'bunter pfeffer']),
    Grundartikel('Paprikapulver', '🧂', _w, ['paprika edelsüß', 'rosenpaprika', 'geräuchertes paprikapulver']),
    Grundartikel('Currypulver', '🍛', _w, ['curry']),
    Grundartikel('Zimt', '🧂', _w, ['zimtstangen', 'zimtpulver']),
    Grundartikel('Kurkuma', '🧂', _w, ['curcuma']),
    Grundartikel('Kreuzkümmel', '🧂', _w, ['cumin']),
    Grundartikel('Kümmel', '🧂', _w),
    Grundartikel('Muskat', '🌰', _w, ['muskatnuss', 'muskatnüsse']),
    Grundartikel('Oregano', '🌿', _w),
    Grundartikel('Thymian', '🌿', _w),
    Grundartikel('Rosmarin', '🌿', _w),
    Grundartikel('Majoran', '🌿', _w, ['bohnenkraut']),
    Grundartikel('Lorbeerblätter', '🍃', _w, ['lorbeer', 'lorbeerblatt']),
    Grundartikel('Nelken', '🧂', _w, ['gewürznelken', 'piment', 'wacholderbeeren', 'sternanis', 'kardamom', 'anis']),
    Grundartikel('Chiliflocken', '🌶️', _w, ['chilipulver', 'cayennepfeffer']),
    Grundartikel('Knoblauchpulver', '🧄', _w, ['knoblauchgranulat', 'zwiebelpulver']),
    Grundartikel('Gewürze', '🧂', _w, ['gewürzmischung', 'safran', 'fenchelsamen', 'senfkörner']),
    Grundartikel('Italienische Kräuter', '🌿', _w, ['kräuter der provence', 'getrocknete kräuter']),
    Grundartikel('Grillgewürz', '🍖', _w, ['steakgewürz', 'hähnchengewürz', 'brathähnchengewürz', 'gyrosgewürz', 'pommesgewürz', 'pommessalz', 'hackfleischgewürz']),
    Grundartikel('Marinade', '🍖', _w, ['grillmarinade', 'fleischmarinade']),
    Grundartikel('Brühe', '🍲', _w, ['bouillon', 'brühwürfel', 'fleischbrühe', 'klare brühe']),
    Grundartikel('Gemüsebrühe', '🥕', _w, ['gemüsebrühe pulver', 'gemüsebouillon']),
    Grundartikel('Hühnerbrühe', '🍗', _w, ['rinderbrühe', 'hühnerbouillon']),
    Grundartikel('Fond', '🍲', _w, ['gemüsefond', 'rinderfond', 'kalbsfond', 'geflügelfond', 'bratenfond']),
    Grundartikel('Maggi', '🍶', _w, ['maggi würze', 'flüssigwürze', 'würze']),
    Grundartikel('Röstzwiebeln', '🧅', _w),
    // ── Süßes & Snacks ────────────────────────────────────────────────────────
    Grundartikel('Schokolade', '🍫', _s, ['tafelschokolade', 'vollmilchschokolade', 'milka', 'ritter sport', 'schoko', 'weiße schokolade', 'lindt']),
    Grundartikel('Zartbitterschokolade', '🍫', _s, ['zartbitter', 'dunkle schokolade', 'bitterschokolade']),
    Grundartikel('Schokoriegel', '🍫', _s, ['snickers', 'mars', 'twix', 'kinderriegel', 'kinder riegel', 'duplo', 'hanuta', 'knoppers', 'kitkat', 'bounty']),
    Grundartikel('Überraschungseier', '🥚', _s, ['überraschungsei', 'ü-ei', 'ü-eier', 'schokobons', 'kinderschokolade']),
    Grundartikel('Schokolinsen', '🍬', _s, ['smarties', 'm&ms']),
    Grundartikel('Schokoküsse', '🍫', _s, ['schokokuss', 'schaumküsse', 'dickmanns']),
    Grundartikel('Schokohase', '🐰', _s, ['osterhase', 'schokoladeneier', 'schokoeier', 'osterschokolade']),
    Grundartikel('Schokonikolaus', '🎅', _s, ['nikolaus', 'weihnachtsmann', 'adventskalender', 'weihnachtsschokolade']),
    Grundartikel('Kekse', '🍪', _s, ['keks', 'cookies', 'gebäck', 'doppelkekse', 'prinzenrolle', 'oreo', 'mürbegebäck']),
    Grundartikel('Butterkekse', '🍪', _s, ['butterkeks', 'leibniz']),
    Grundartikel('Waffeln', '🧇', _s, ['neapolitaner', 'waffelröllchen', 'eiswaffeln', 'manner']),
    Grundartikel('Belgische Waffeln', '🧇', _s, ['frische waffeln', 'lütticher waffeln']),
    Grundartikel('Gummibärchen', '🐻', _s, ['haribo', 'fruchtgummi', 'weingummi', 'saure schlangen', 'goldbären', 'gummitiere']),
    Grundartikel('Lakritz', '🖤', _s, ['lakritze', 'lakritzschnecken']),
    Grundartikel('Bonbons', '🍬', _s, ['bonbon', 'zuckerl', 'hustenbonbons', 'pfefferminz', 'pfefferminzbonbons', 'karamellbonbons', 'toffee', 'tic tac']),
    Grundartikel('Lutscher', '🍭', _s, ['lolli', 'lollis', 'zuckerwatte']),
    Grundartikel('Kaugummi', '🍬', _s, ['kaugummis']),
    Grundartikel('Marshmallows', '🍡', _s, ['mäusespeck', 'schaumzucker']),
    Grundartikel('Süßigkeiten', '🍬', _s, ['süßes', 'naschzeug', 'süßkram']),
    Grundartikel('Chips', '🥔', _s, ['kartoffelchips', 'pringles', 'paprikachips', 'linsenchips', 'kesselchips']),
    Grundartikel('Tortillachips', '🌽', _s, ['nachos', 'tortilla-chips', 'doritos']),
    Grundartikel('Erdnussflips', '🥜', _s, ['flips']),
    Grundartikel('Erdnüsse', '🥜', _s, ['geröstete erdnüsse', 'gesalzene erdnüsse', 'erdnuss', 'wasabi-nüsse', 'gebrannte mandeln']),
    Grundartikel('Studentenfutter', '🥜', _s, ['trail mix', 'nuss-frucht-mix']),
    Grundartikel('Salzstangen', '🥨', _s, ['salzbrezeln', 'salzgebäck', 'grissini']),
    Grundartikel('Cracker', '🍘', _s, ['tuc', 'käsecracker', 'partycracker', 'brotchips']),
    Grundartikel('Knabberzeug', '🥨', _s, ['snacks', 'knabbereien', 'knabbermischung', 'knabbergebäck', 'snack']),
    Grundartikel('Popcorn', '🍿', _s, ['mikrowellenpopcorn', 'popcornmais']),
    Grundartikel('Müsliriegel', '🍫', _s, ['riegel', 'energieriegel', 'nussriegel', 'corny', 'fruchtriegel']),
    Grundartikel('Proteinriegel', '💪', _s, ['eiweißriegel']),
    Grundartikel('Pralinen', '🍫', _s, ['merci', 'ferrero', 'mon chéri', 'raffaello', 'rocher', 'toffifee', 'celebrations']),
    Grundartikel('Lebkuchen', '🍪', _s, ['elisenlebkuchen', 'pfefferkuchen', 'printen']),
    Grundartikel('Spekulatius', '🍪', _s, ['zimtsterne', 'vanillekipferl', 'dominosteine', 'weihnachtsgebäck', 'plätzchen']),
    Grundartikel('Stollen', '🍰', _s, ['christstollen', 'marzipanstollen', 'panettone']),
    // ── Getränke ──────────────────────────────────────────────────────────────
    Grundartikel('Wasser', '💧', _g, ['mineralwasser', 'sprudel', 'sprudelwasser', 'medium', 'wasser medium', 'wasserkasten', 'kasten wasser', 'selters', 'tafelwasser']),
    Grundartikel('Stilles Wasser', '💧', _g, ['wasser still', 'volvic']),
    Grundartikel('Saft', '🧃', _g, ['nektar', 'direktsaft', 'fruchtsaft', 'kirschsaft', 'ananassaft', 'johannisbeersaft', 'gemüsesaft', 'cranberrysaft']),
    Grundartikel('Orangensaft', '🧃', _g, ['o-saft', 'hohes c']),
    Grundartikel('Apfelsaft', '🧃', _g, ['naturtrüber apfelsaft']),
    Grundartikel('Multivitaminsaft', '🧃', _g, ['multisaft', 'multivitamin']),
    Grundartikel('Traubensaft', '🧃', _g),
    Grundartikel('Tomatensaft', '🍅', _g),
    Grundartikel('Kindersaft', '🧃', _g, ['capri-sonne', 'trinkpäckchen', 'durstlöscher', 'saftpäckchen']),
    Grundartikel('Smoothie', '🥤', _g, ['smoothies', 'ingwer-shot', 'ingwershot']),
    Grundartikel('Apfelschorle', '🧃', _g, ['schorle', 'saftschorle', 'rhabarberschorle']),
    Grundartikel('Cola', '🥤', _g, ['coca-cola', 'pepsi']),
    Grundartikel('Cola Zero', '🥤', _g, ['cola light', 'light cola', 'coke zero']),
    Grundartikel('Limonade', '🥤', _g, ['limo', 'fanta', 'sprite', 'orangenlimonade', 'zitronenlimonade', 'bionade', 'brause']),
    Grundartikel('Spezi', '🥤', _g, ['cola-mix', 'colamix', 'mezzo mix']),
    Grundartikel('Eistee', '🧋', _g, ['ice tea', 'eistee pfirsich', 'eistee zitrone']),
    Grundartikel('Tonic Water', '🥤', _g, ['tonic', 'bitter lemon', 'ginger ale', 'ginger beer']),
    Grundartikel('Energydrink', '⚡', _g, ['energy drink', 'red bull', 'monster', 'energy']),
    Grundartikel('Sportgetränk', '⚡', _g, ['iso drink', 'isogetränk', 'isotonisches getränk', 'vitaminwasser', 'brausetabletten']),
    Grundartikel('Kokoswasser', '🥥', _g, ['aloe-vera-saft']),
    Grundartikel('Getränkesirup', '🧃', _g, ['sirup getränk', 'sodastream sirup', 'holundersirup', 'himbeersirup', 'grenadine']),
    Grundartikel('CO2-Zylinder', '🫧', _g, ['sodastream', 'co2', 'kohlensäurezylinder']),
    Grundartikel('Bier', '🍺', _g, ['pils', 'helles', 'kasten bier', 'bierkasten', 'export', 'pilsener', 'kellerbier', 'kölsch', 'dosenbier', 'schwarzbier']),
    Grundartikel('Weizenbier', '🍺', _g, ['weißbier', 'hefeweizen', 'weizen']),
    Grundartikel('Radler', '🍺', _g, ['alster', 'biermischgetränk']),
    Grundartikel('Alkoholfreies Bier', '🍺', _g, ['malzbier', 'bier alkoholfrei']),
    Grundartikel('Wein', '🍷', _g, ['tischwein', 'kochwein', 'weinschorle']),
    Grundartikel('Rotwein', '🍷', _g),
    Grundartikel('Weißwein', '🥂', _g, ['riesling', 'grauburgunder', 'chardonnay']),
    Grundartikel('Roséwein', '🍷', _g, ['rosé']),
    Grundartikel('Sekt', '🍾', _g, ['prosecco', 'champagner', 'secco', 'crémant', 'schaumwein']),
    Grundartikel('Glühwein', '🍷', _g, ['kinderpunsch', 'punsch', 'eierpunsch']),
    Grundartikel('Cider', '🍺', _g, ['apfelwein', 'most', 'federweißer']),
    Grundartikel('Spirituosen', '🥃', _g, ['schnaps', 'whisky', 'whiskey', 'rum', 'korn', 'tequila', 'cognac', 'weinbrand', 'ouzo', 'raki', 'obstler']),
    Grundartikel('Wodka', '🍸', _g, ['vodka']),
    Grundartikel('Gin', '🍸', _g),
    Grundartikel('Likör', '🥃', _g, ['eierlikör', 'baileys', 'jägermeister', 'amaretto', 'limoncello', 'kräuterlikör']),
    Grundartikel('Aperitif', '🍹', _g, ['aperol', 'campari', 'martini', 'wermut', 'cocktails', 'hugo']),
    Grundartikel('Kaffee', '☕', _g, ['gemahlener kaffee', 'filterkaffee', 'kaffeepulver', 'entkoffeinierter kaffee']),
    Grundartikel('Kaffeebohnen', '☕', _g, ['ganze bohnen']),
    Grundartikel('Espresso', '☕', _g, ['espressobohnen']),
    Grundartikel('Kaffeepads', '☕', _g, ['pads', 'senseo']),
    Grundartikel('Kaffeekapseln', '☕', _g, ['kapseln', 'nespresso', 'dolce gusto', 'tassimo']),
    Grundartikel('Instantkaffee', '☕', _g, ['löslicher kaffee', 'nescafé']),
    Grundartikel('Cappuccino', '☕', _g, ['cappuccinopulver', 'latte macchiato', 'milchschaumpulver']),
    Grundartikel('Getreidekaffee', '☕', _g, ['malzkaffee', 'landkaffee', 'muckefuck']),
    Grundartikel('Tee', '🍵', _g, ['teebeutel', 'loser tee', 'chai', 'chai tee', 'ostfriesentee']),
    Grundartikel('Schwarzer Tee', '🍵', _g, ['schwarztee', 'earl grey', 'darjeeling']),
    Grundartikel('Grüner Tee', '🍵', _g, ['weißer tee', 'matcha']),
    Grundartikel('Kräutertee', '🌿', _g, ['ingwertee', 'fencheltee', 'salbeitee', 'brennnesseltee', 'rooibostee', 'bauchtee', 'erkältungstee', 'schlaftee']),
    Grundartikel('Früchtetee', '🍓', _g, ['hagebuttentee', 'apfeltee']),
    Grundartikel('Pfefferminztee', '🌿', _g, ['minztee']),
    Grundartikel('Kamillentee', '🌼', _g),
    Grundartikel('Kakao', '☕', _g, ['kakaopulver', 'kaba', 'trinkschokolade', 'heiße schokolade', 'nesquik', 'ovomaltine']),
    Grundartikel('Proteinpulver', '💪', _g, ['eiweißpulver', 'whey', 'proteinshake', 'eiweißshake', 'trinkmahlzeit']),
    // ── Papier & Hygiene ──────────────────────────────────────────────────────
    Grundartikel('Toilettenpapier', '🧻', _d, ['klopapier', 'klorolle', 'wc-papier', 'klorollen']),
    Grundartikel('Feuchtes Toilettenpapier', '🧻', _d, ['feuchttücher klo', 'feuchtes klopapier']),
    Grundartikel('Küchenrolle', '🧻', _d, ['küchenpapier', 'haushaltsrolle', 'zewa', 'küchentücher', 'küchenkrepp']),
    Grundartikel('Taschentücher', '🤧', _d, ['tempo', 'tempos', 'papiertaschentücher']),
    Grundartikel('Kosmetiktücher', '🤧', _d, ['taschentuchbox']),
    Grundartikel('Servietten', '🧻', _d, ['serviette', 'papierservietten']),
    Grundartikel('Zahnpasta', '🪥', _d, ['zahncreme', 'zahngel', 'kinderzahnpasta']),
    Grundartikel('Zahnbürste', '🪥', _d, ['zahnbürsten', 'handzahnbürste']),
    Grundartikel('Aufsteckbürsten', '🪥', _d, ['bürstenköpfe', 'zahnbürstenköpfe']),
    Grundartikel('Zahnseide', '🦷', _d, ['interdentalbürsten', 'zahnzwischenraumbürsten', 'zahnpflege']),
    Grundartikel('Mundspülung', '🦷', _d, ['mundwasser', 'mundspray']),
    Grundartikel('Gebissreiniger', '🦷', _d, ['haftcreme', 'corega tabs', 'kukident']),
    Grundartikel('Duschgel', '🧴', _d, ['duschbad', 'pflegedusche', 'duschcreme', 'waschlotion', 'duschöl']),
    Grundartikel('Schaumbad', '🛁', _d, ['badezusatz', 'badesalz', 'badeschaum', 'badekugel']),
    Grundartikel('Shampoo', '🧴', _d, ['haarshampoo', 'trockenshampoo', 'anti-schuppen-shampoo']),
    Grundartikel('Haarspülung', '🧴', _d, ['spülung', 'conditioner', 'haarkur', 'haaröl']),
    Grundartikel('Haarstyling', '💇', _d, ['haarpflege', 'haarspray', 'haargel', 'haarwachs', 'schaumfestiger']),
    Grundartikel('Haarfarbe', '💇', _d, ['haartönung', 'tönung', 'blondierung']),
    Grundartikel('Haargummis', '🎀', _d, ['haarspangen', 'haarklammern', 'haarbürste', 'kamm']),
    Grundartikel('Seife', '🧼', _d, ['handseife', 'flüssigseife', 'seifenspender', 'stückseife', 'seife nachfüllbeutel']),
    Grundartikel('Desinfektionsmittel', '🧴', _d, ['handdesinfektion', 'desinfektionstücher', 'desinfektionsspray']),
    Grundartikel('Deo', '🧴', _d, ['deodorant', 'deospray', 'deoroller', 'antitranspirant']),
    Grundartikel('Creme', '🧴', _d, ['hautcreme', 'vaseline', 'melkfett']),
    Grundartikel('Bodylotion', '🧴', _d, ['lotion', 'körpercreme', 'körperlotion']),
    Grundartikel('Handcreme', '🧴', _d),
    Grundartikel('Gesichtscreme', '🧴', _d, ['tagescreme', 'nachtcreme', 'gesichtspflege', 'augencreme', 'anti-falten-creme']),
    Grundartikel('Gesichtsreinigung', '🧴', _d, ['mizellenwasser', 'waschgel', 'gesichtswasser', 'abschminktücher', 'make-up entferner', 'gesichtsmaske', 'peeling']),
    Grundartikel('Lippenpflege', '💋', _d, ['labello', 'lippenbalsam', 'lippenpflegestift']),
    Grundartikel('Sonnencreme', '☀️', _d, ['sonnenmilch', 'sonnenspray', 'after sun', 'sonnenschutz']),
    Grundartikel('Mückenschutz', '🦟', _d, ['insektenschutz', 'insektenspray', 'mückenspray', 'zeckenspray', 'autan']),
    Grundartikel('Schminke', '💄', _d, ['make-up', 'make up', 'mascara', 'wimperntusche', 'lippenstift', 'puder', 'lidschatten', 'kosmetik', 'concealer']),
    Grundartikel('Nagellack', '💅', _d, ['nagellackentferner', 'nagelfeile', 'nagelschere']),
    Grundartikel('Parfum', '🌸', _d, ['parfüm', 'eau de toilette', 'aftershave', 'after shave', 'rasierwasser']),
    Grundartikel('Rasierer', '🪒', _d, ['einwegrasierer', 'nassrasierer']),
    Grundartikel('Rasierklingen', '🪒', _d, ['ersatzklingen', 'gillette']),
    Grundartikel('Rasierschaum', '🪒', _d, ['rasiergel', 'rasiercreme', 'enthaarungscreme', 'wachsstreifen']),
    Grundartikel('Wattepads', '⚪', _d, ['abschminkpads', 'watte']),
    Grundartikel('Wattestäbchen', '⚪', _d, ['ohrenstäbchen', 'q-tips']),
    Grundartikel('Damenhygiene', '🩷', _d, ['binden', 'damenbinden', 'periodenslip', 'monatshygiene']),
    Grundartikel('Tampons', '🩷', _d, ['tampon', 'menstruationstasse', 'o.b.']),
    Grundartikel('Slipeinlagen', '🩷', _d, ['inkontinenzeinlagen', 'inkontinenz']),
    Grundartikel('Kondome', '🩷', _d, ['kondom', 'gleitgel', 'schwangerschaftstest']),
    // ── Gesundheit ────────────────────────────────────────────────────────────
    Grundartikel('Pflaster', '🩹', _d, ['verbandszeug', 'verband', 'blasenpflaster', 'mullbinden', 'wundsalbe', 'tape']),
    Grundartikel('Schmerztabletten', '💊', _d, ['kopfschmerztabletten', 'ibuprofen', 'paracetamol', 'aspirin', 'medikamente', 'tabletten', 'medizin']),
    Grundartikel('Nasenspray', '🤧', _d, ['meerwasserspray']),
    Grundartikel('Halstabletten', '💊', _d, ['halsschmerztabletten', 'hustensaft', 'hustenlöser', 'erkältungsmittel', 'erkältungsbad']),
    Grundartikel('Vitamine', '💊', _d, ['vitamin c', 'vitamin d', 'magnesium', 'zink', 'eisentabletten', 'nahrungsergänzung', 'omega 3']),
    Grundartikel('Kontaktlinsenlösung', '👁️', _d, ['kontaktlinsenmittel', 'kontaktlinsen', 'augentropfen']),
    Grundartikel('Ohrstöpsel', '👂', _d, ['ohropax']),
    Grundartikel('Einmalhandschuhe', '🧤', _d, ['latexhandschuhe']),
    Grundartikel('Fieberthermometer', '🌡️', _d, ['corona-test', 'schnelltest', 'mundschutz']),
    // ── Putzen & Waschen ──────────────────────────────────────────────────────
    Grundartikel('Spülmittel', '🧽', _d, ['spüli', 'pril', 'handspülmittel', 'geschirrspülmittel', 'fairy']),
    Grundartikel('Spülmaschinentabs', '🧽', _d, ['geschirrspültabs', 'tabs', 'somat', 'finish', 'spülmaschinenpulver']),
    Grundartikel('Klarspüler', '🧽', _d),
    Grundartikel('Spülmaschinensalz', '🧂', _d, ['regeneriersalz', 'spülmaschinenreiniger', 'maschinenpfleger']),
    Grundartikel('Schwämme', '🧽', _d, ['schwamm', 'spülschwamm', 'topfreiniger', 'topfschwämme', 'stahlwolle', 'schmutzradierer']),
    Grundartikel('Spültücher', '🧽', _d, ['spültuch', 'putzlappen', 'mikrofasertuch', 'mikrofasertücher', 'schwammtücher', 'putztücher', 'staubtuch', 'bodentuch', 'lappen', 'wischtücher']),
    Grundartikel('Spülbürste', '🧽', _d, ['spülbürsten', 'klobürste', 'wc-bürste']),
    Grundartikel('Gummihandschuhe', '🧤', _d, ['putzhandschuhe', 'spülhandschuhe', 'haushaltshandschuhe']),
    Grundartikel('Besen', '🧹', _d, ['handfeger', 'kehrblech', 'wischmopp', 'wischer', 'staubwedel', 'putzeimer', 'eimer', 'fensterabzieher']),
    Grundartikel('Reiniger', '🧴', _d, ['allzweckreiniger', 'putzmittel', 'neutralreiniger', 'essigreiniger', 'meister proper', 'küchenreiniger', 'sagrotan']),
    Grundartikel('Badreiniger', '🛁', _d, ['duschreiniger', 'kalkreiniger', 'schimmelentferner', 'schimmelspray']),
    Grundartikel('Glasreiniger', '🪟', _d, ['fensterreiniger']),
    Grundartikel('Bodenreiniger', '🧴', _d, ['wischpflege', 'parkettpflege', 'holzpflege', 'möbelpolitur']),
    Grundartikel('Fettlöser', '🧴', _d, ['backofenreiniger', 'grillreiniger', 'edelstahlreiniger', 'ceranfeldreiniger', 'scheuermilch']),
    Grundartikel('Entkalker', '🫖', _d, ['zitronensäure']),
    Grundartikel('Abflussreiniger', '🚿', _d, ['rohrreiniger', 'abflussfrei']),
    Grundartikel('WC-Reiniger', '🚽', _d, ['wc reiniger', 'wc-ente', 'domestos', 'kloreiniger', 'toilettenreiniger']),
    Grundartikel('WC-Steine', '🚽', _d, ['klostein', 'klosteine', 'wc-stein', 'wc-duftspüler']),
    Grundartikel('Waschmittel', '🧺', _d, ['vollwaschmittel', 'flüssigwaschmittel', 'waschpulver', 'persil', 'ariel', 'pods', 'caps']),
    Grundartikel('Colorwaschmittel', '🧺', _d, ['buntwaschmittel', 'schwarzwaschmittel']),
    Grundartikel('Feinwaschmittel', '🧺', _d, ['wollwaschmittel', 'sportwaschmittel']),
    Grundartikel('Weichspüler', '🧺', _d, ['lenor', 'wäscheduft', 'wäscheparfüm']),
    Grundartikel('Hygienespüler', '🧺', _d, ['sagrotan wäsche']),
    Grundartikel('Fleckenentferner', '🧺', _d, ['fleckensalz', 'vanish', 'gallseife', 'bleichmittel', 'entfärber', 'farbfangtücher']),
    Grundartikel('Wäscheklammern', '🧺', _d, ['wäscheleine', 'bügelwasser', 'destilliertes wasser', 'wäschenetz']),
    Grundartikel('Raumduft', '🌸', _d, ['lufterfrischer', 'raumspray', 'duftstäbchen', 'febreze', 'textilerfrischer']),
    Grundartikel('Staubsaugerbeutel', '🧹', _d),
    Grundartikel('Insektenmittel', '🐜', _d, ['ameisenköder', 'fliegenfänger', 'mottenpapier', 'mottenkugeln', 'insektenvernichter', 'mausefalle']),
    // ── Haushalt ──────────────────────────────────────────────────────────────
    Grundartikel('Müllbeutel', '🗑️', _d, ['müllsäcke', 'müllsack', 'mülltüten', 'abfallbeutel', 'restmüllbeutel']),
    Grundartikel('Biobeutel', '🗑️', _d, ['biomüllbeutel', 'kompostbeutel']),
    Grundartikel('Gelbe Säcke', '🗑️', _d, ['gelber sack']),
    Grundartikel('Alufolie', '📦', _d, ['aluminiumfolie', 'grillschalen', 'aluschalen']),
    Grundartikel('Frischhaltefolie', '📦', _d, ['klarsichtfolie']),
    Grundartikel('Backpapier', '📦', _d, ['backfolie']),
    Grundartikel('Muffinförmchen', '🧁', _d, ['papierförmchen', 'backförmchen']),
    Grundartikel('Gefrierbeutel', '📦', _d, ['zipbeutel', 'allzweckbeutel', 'bratschlauch', 'eiswürfelbeutel']),
    Grundartikel('Butterbrotpapier', '📦', _d, ['butterbrottüten', 'brottüten']),
    Grundartikel('Brotdose', '📦', _d, ['brotdosen', 'frischhaltedose', 'frischhaltedosen', 'vorratsdosen', 'tupperdose']),
    Grundartikel('Kaffeefilter', '☕', _d, ['filtertüten', 'teefilter']),
    Grundartikel('Wasserfilter', '💧', _d, ['filterkartuschen', 'brita']),
    Grundartikel('Einmachgläser', '🫙', _d, ['einmachglas', 'gummiringe']),
    Grundartikel('Zahnstocher', '🥢', _d, ['schaschlikspieße holz', 'holzspieße', 'spieße holz']),
    Grundartikel('Partygeschirr', '🍽️', _d, ['pappteller', 'pappbecher', 'strohhalme', 'trinkhalme', 'partybedarf', 'plastikbecher', 'einwegbesteck', 'einweggeschirr']),
    Grundartikel('Luftballons', '🎈', _d, ['luftballon', 'girlande', 'partydeko', 'wunderkerzen', 'geburtstagskerzen']),
    Grundartikel('Kerzen', '🕯️', _d, ['kerze', 'duftkerzen', 'stumpenkerzen']),
    Grundartikel('Teelichter', '🕯️', _d, ['teelicht']),
    Grundartikel('Feuerzeug', '🔥', _d, ['streichhölzer', 'feuerzeuge', 'streichholz']),
    Grundartikel('Batterien', '🔋', _d, ['batterie', 'akkus', 'aa batterien', 'aaa batterien', 'knopfzellen']),
    Grundartikel('Glühbirne', '💡', _d, ['leuchtmittel', 'led lampe', 'glühbirnen', 'led-lampe']),
    Grundartikel('Verlängerungskabel', '🔌', _d, ['steckdosenleiste', 'ladekabel']),
    Grundartikel('Klebeband', '🩹', _d, ['tesafilm', 'tesa', 'paketband', 'packband', 'panzertape']),
    Grundartikel('Kleber', '🧴', _d, ['sekundenkleber', 'klebstoff', 'alleskleber', 'klebestift', 'uhu']),
    Grundartikel('Grillkohle', '🔥', _d, ['holzkohle', 'briketts', 'kohle', 'grillbriketts']),
    Grundartikel('Grillanzünder', '🔥', _d, ['anzünder', 'kaminholz', 'brennholz', 'brennspiritus']),
    Grundartikel('Blumen', '💐', _d, ['blumenstrauß', 'rosen', 'tulpen', 'schnittblumen', 'zimmerpflanze']),
    Grundartikel('Blumenerde', '🪴', _d, ['pflanzenerde', 'dünger', 'blumendünger', 'blumentopf', 'erde']),
    Grundartikel('Blumensamen', '🌱', _d, ['saatgut', 'samen']),
    Grundartikel('Geschenk', '🎁', _d, ['geschenkgutschein', 'gutschein', 'spielzeug']),
    Grundartikel('Geschenkpapier', '🎁', _d, ['geschenktüte', 'geschenkband']),
    Grundartikel('Glückwunschkarte', '💌', _d, ['karte', 'geburtstagskarte', 'grußkarte']),
    Grundartikel('Zeitschrift', '📰', _d, ['zeitung', 'fernsehzeitung', 'zeitschriften', 'buch']),
    Grundartikel('Stifte', '🖊️', _d, ['kugelschreiber', 'bleistift', 'filzstifte', 'buntstifte', 'radiergummi']),
    Grundartikel('Schulheft', '📓', _d, ['schreibblock', 'block', 'hefte', 'notizbuch', 'collegeblock', 'collegeblöcke']),
    Grundartikel('Druckerpapier', '🖨️', _d, ['kopierpapier', 'druckerpatronen', 'druckerpatrone', 'briefumschläge', 'briefmarken']),
    Grundartikel('Schuhpflege', '👞', _d, ['schuhcreme', 'imprägnierspray', 'einlegesohlen', 'schnürsenkel']),
    Grundartikel('Socken', '🧦', _d, ['strümpfe', 'strumpfhose', 'unterwäsche', 'feinstrumpfhose']),
    Grundartikel('Nähzeug', '🧵', _d, ['nähgarn', 'sicherheitsnadeln', 'knöpfe']),
    Grundartikel('Scheibenreiniger', '🚗', _d, ['frostschutz', 'scheibenfrostschutz', 'eiskratzer', 'motoröl', 'scheibenwischwasser']),
    Grundartikel('Streusalz', '❄️', _d, ['streugut']),
    Grundartikel('Zigaretten', '🚬', _d, ['tabak', 'kippen', 'blättchen', 'drehtabak']),
    Grundartikel('Pfand', '♻️', _d, ['pfandflaschen', 'leergut', 'pfandflaschen wegbringen']),
    // ── Baby ──────────────────────────────────────────────────────────────────
    Grundartikel('Windeln', '👶', _k, ['windel', 'pampers', 'pants', 'schwimmwindeln', 'höschenwindeln']),
    Grundartikel('Feuchttücher', '👶', _k, ['babytücher', 'pflegetücher', 'babyfeuchttücher']),
    Grundartikel('Babymilch', '🍼', _k, ['milchpulver', 'pre-milch', 'folgemilch', 'säuglingsmilch', 'kindermilch', 'pre milch', 'hipp milch']),
    Grundartikel('Babynahrung', '🍼', _k, ['babykost', 'babyessen']),
    Grundartikel('Babybrei', '🥣', _k, ['gläschen', 'breigläschen', 'milchbrei', 'getreidebrei', 'babygläschen']),
    Grundartikel('Quetschies', '🥤', _k, ['quetschie', 'quetschbeutel', 'fruchtpüree']),
    Grundartikel('Babysnacks', '🍪', _k, ['babykekse', 'hirsekringel', 'maisstangen']),
    Grundartikel('Babypflege', '👶', _k, ['babyöl', 'babyshampoo', 'babycreme', 'babybad']),
    Grundartikel('Wundschutzcreme', '👶', _k, ['penatencreme', 'babypuder']),
    Grundartikel('Schnuller', '👶', _k, ['babyflasche', 'babyflaschen', 'sauger', 'stilleinlagen', 'wickelunterlagen']),
    // ── Tier ──────────────────────────────────────────────────────────────────
    Grundartikel('Katzenfutter', '🐈', _h, ['whiskas', 'felix']),
    Grundartikel('Katzennassfutter', '🐈', _h, ['nassfutter']),
    Grundartikel('Katzentrockenfutter', '🐈', _h, ['trockenfutter']),
    Grundartikel('Katzensnacks', '🐈', _h, ['katzenmilch', 'katzenleckerli']),
    Grundartikel('Katzenstreu', '🐈', _h, ['streu']),
    Grundartikel('Hundefutter', '🐕', _h, ['hundenassfutter', 'hundetrockenfutter', 'pedigree']),
    Grundartikel('Hundesnacks', '🦴', _h, ['kauknochen', 'leckerli', 'hundeleckerli', 'kaustangen', 'hundekekse']),
    Grundartikel('Hundekotbeutel', '🐕', _h, ['kotbeutel', 'hundebeutel']),
    Grundartikel('Vogelfutter', '🐦', _h, ['meisenknödel', 'sittichfutter', 'sonnenblumenkerne vögel', 'vogelsand']),
    Grundartikel('Nagerfutter', '🐹', _h, ['kaninchenfutter', 'hamsterfutter', 'meerschweinchenfutter']),
    Grundartikel('Kleintierstreu', '🐹', _h, ['heu', 'stroh', 'einstreu']),
    Grundartikel('Fischfutter', '🐠', _h),
    Grundartikel('Tierfutter', '🐾', _h, ['haustierbedarf', 'flohmittel', 'zeckenmittel']),
  ];

  // ── Erkennung ────────────────────────────────────────────────────────────

  static Map<String, Grundartikel>? _index;
  static List<String>? _suffixKeys;

  /// Klein, Umlaute als ae/oe/ue, ß als ss, Akzente weg, "Soße" wie "Sauce".
  /// So findet "sau" auch Sauerkraut und "mo" auch Möhren.
  static String _norm(String s) {
    var t = s.toLowerCase();
    _letters.forEach((from, to) => t = t.replaceAll(from, to));
    return t
        .replaceAll('sosse', 'sauce')
        .replaceAll(RegExp(r'[^a-z0-9\- ]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static const _letters = {
    'ä': 'ae', 'ö': 'oe', 'ü': 'ue', 'ß': 'ss', //
    'é': 'e', 'è': 'e', 'ê': 'e', 'à': 'a', 'â': 'a', 'î': 'i', 'ç': 'c', 'ć': 'c', 'č': 'c', 'ñ': 'n', 'ž': 'z',
  };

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

  /// Vorschläge beim Tippen. Reihenfolge: Name genau, Synonym genau, Name
  /// beginnt so, Synonym beginnt so, steht irgendwo drin. Passt nichts, gilt
  /// ein Tippfehler als Treffer ("Klöse" → Klöße).
  static List<Grundartikel> search(String query, {int limit = 5}) {
    final q = _norm(query);
    if (q.length < 2) return const [];
    final typed = query.trim().toLowerCase();
    final ranked = <(int, Grundartikel)>[];
    for (final (a, keys) in _searchKeys) {
      var r = _rank(q, keys);
      if (r == null) continue;
      // "klo" meint zuerst Klopapier, erst danach Klöße (nur ohne Umlaut gleich)
      if (r == 2 && !a.name.toLowerCase().startsWith(typed) && _plain.hasMatch(typed)) r = 3;
      ranked.add((r, a));
    }
    // Synonyme mitten im Wort ("eier" in Eiernudeln) nur, wenn sonst wenig passt
    if (ranked.where((e) => e.$1 < 5).length >= 3) ranked.removeWhere((e) => e.$1 == 5);
    if (ranked.isEmpty && q.length >= 4) {
      for (final (a, keys) in _searchKeys) {
        if (keys.any((k) => _oneTypo(q, k))) ranked.add((0, a));
      }
    }
    ranked.sort((x, y) {
      final byRank = x.$1.compareTo(y.$1);
      if (byRank != 0) return byRank;
      // Name passt: kürzester zuerst. Nur Synonym passt: Reihenfolge der Liste.
      final byLength = x.$1 == 3 ? 0 : x.$2.name.length.compareTo(y.$2.name.length);
      return byLength != 0 ? byLength : _order[x.$2.name]!.compareTo(_order[y.$2.name]!);
    });
    return [for (final e in ranked.take(limit)) e.$2];
  }

  static final _plain = RegExp(r'^[a-z]+$');
  static final _order = {for (final (i, a) in all.indexed) a.name: i};

  /// Der Artikel, den der Text genau nennt (Name oder Synonym), oder null.
  static Grundartikel? exact(String text) {
    final t = _norm(text);
    return _byKey[t.startsWith('bio ') ? t.substring(4) : t];
  }

  /// true, wenn das Produkt mit diesem Namen und diesen Suchwörtern der
  /// Artikel ist. "Brauner Zucker" ist nicht "Weißer Haushaltszucker", und
  /// Fleisch ist nicht vegan. null = lässt sich nicht sagen.
  bool? isProduct(String productName, List<String> aliases) {
    final name = _norm(productName);
    if (category == _f && name.contains('vegan') && !_norm(this.name).contains('veg')) {
      if (find(productName)?.name != this.name) return false;
    }
    final kinds = {
      for (final a in [productName, ...aliases])
        if (exact(a) case final hit?) hit.name,
    };
    if (kinds.isEmpty) {
      // "Espresso Ganze Bohnen": längster Wortanfang des Namens
      final words = (name.startsWith('bio ') ? name.substring(4) : name).split(' ');
      for (var n = words.length; n > 0 && kinds.isEmpty; n--) {
        final hit = exact(words.take(n).join(' '))?.name;
        if (hit != null) kinds.add(hit);
      }
    }
    if (kinds.isEmpty) return null;
    // "Bio Espresso Ganze Bohnen" heißt schon so, auch wenn es Bohnen sind
    if (category == _g && RegExp('^(bio )?${RegExp.escape(_norm(this.name))} ').hasMatch(name)) return true;
    // Der allgemeine Artikel umfasst den genaueren: Joghurt → Griechischer Joghurt
    final own = _norm(this.name);
    return kinds.any((k) => k == this.name || _norm(k).contains(own));
  }

  /// true, wenn die Eingabe Name oder Synonym genau trifft oder der Name so
  /// beginnt, auch mit einem Tippfehler im Namen. Dann gehört der Artikel nach oben, vor ungefähre Preis-Treffer.
  /// Mit [typos] = false zählt nur, was ohne Tippfehler passt.
  bool matchesStart(String query, {bool typos = true}) {
    final q = _norm(query);
    if (q.length < 3) return false;
    if ((_rank(q, [_norm(name), ...synonyms.map(_norm)]) ?? 9) <= 2) return true;
    return typos && q.length >= 4 && _oneTypo(q, _norm(name));
  }

  static List<(Grundartikel, List<String>)>? _keysCache;
  static List<(Grundartikel, List<String>)> get _searchKeys => _keysCache ??= [
        for (final a in all) (a, [_norm(a.name), ...a.synonyms.map(_norm)]),
      ];

  static int? _rank(String q, List<String> keys) {
    if (keys.first == q) return 0;
    if (keys.contains(q)) return 1;
    if (keys.first.startsWith(q)) return 2;
    if (keys.any((k) => k.startsWith(q))) return 3;
    if (keys.first.contains(q)) return 4;
    if (keys.any((k) => k.contains(q))) return 5;
    return null;
  }

  /// Höchstens ein Buchstabe falsch, zu viel oder zu wenig, bezogen auf den Wortanfang.
  static bool _oneTypo(String q, String key) {
    var i = 0;
    while (i < q.length && i < key.length && q[i] == key[i]) {
      i++;
    }
    if (i < 2) return false; // die ersten zwei Buchstaben müssen stimmen
    final rest = key.substring(i);
    return (rest.isNotEmpty && rest.substring(1).startsWith(_from(q, i + 1))) ||
        rest.startsWith(_from(q, i + 1)) ||
        (rest.isNotEmpty && rest.substring(1).startsWith(_from(q, i)));
  }

  static String _from(String s, int i) => i >= s.length ? '' : s.substring(i);
}
