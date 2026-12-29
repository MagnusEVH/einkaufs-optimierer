// app/lib/core/services/grundartikel.dart
//
// Alltagsartikel wie bei Bring!: Name, Icon, Warengruppe, Synonyme. Getrennt
// vom Preis-Katalog (products_seed_250.json). Ein Listeneintrag, der hier
// steht, gilt als bekannt (Icon, Warengruppe, kein "Bitte prüfen"), auch ohne
// Preis. Selbst zusammengestellt, am 26.12.2026 gegen Warenverzeichnisse und
// regionale Küchenwörter (Topfen, Faschiertes …) auf Lücken geprüft.
//
// Eigener Eintrag statt Synonym, sobald man etwas anderes in den Wagen legt:
// "Gulasch" ist nicht "Rindfleisch". Icon = `bild:<motiv-id>` aus
// app/tool/icons/bilder/ und darf grob sein (Klasse genügt).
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
    Grundartikel('Äpfel', 'bild:apfel', _o, ['apfel']),
    Grundartikel('Birnen', 'bild:birne', _o, ['birne']),
    Grundartikel('Bananen', 'bild:banane', _o, ['banane']),
    Grundartikel('Orangen', 'bild:orange', _o, ['orange', 'apfelsine', 'apfelsinen', 'blutorangen']),
    Grundartikel('Mandarinen', 'bild:mandarine', _o, ['mandarine', 'clementinen', 'clementine', 'klementinen', 'satsumas']),
    Grundartikel('Zitronen', 'bild:zitrone', _o, ['zitrone']),
    Grundartikel('Limetten', 'bild:limette', _o, ['limette']),
    Grundartikel('Grapefruit', 'bild:orange', _o, ['pampelmuse', 'pomelo']),
    Grundartikel('Weintrauben', 'bild:weintrauben', _o, ['trauben', 'traube', 'weintraube']),
    Grundartikel('Erdbeeren', 'bild:erdbeere', _o, ['erdbeere']),
    Grundartikel('Himbeeren', 'bild:himbeere', _o, ['himbeere']),
    Grundartikel('Heidelbeeren', 'bild:heidelbeere', _o, ['blaubeeren', 'blaubeere', 'heidelbeere']),
    Grundartikel('Brombeeren', 'bild:brombeere', _o, ['brombeere']),
    Grundartikel('Johannisbeeren', 'bild:johannisbeere', _o, ['johannisbeere', 'ribisel']),
    Grundartikel('Stachelbeeren', 'bild:beeren', _o, ['stachelbeere']),
    Grundartikel('Cranberries', 'bild:beeren', _o, ['cranberry', 'preiselbeeren']),
    Grundartikel('Beeren', 'bild:beeren', _o, ['beerenmischung', 'beerenmix']),
    Grundartikel('Kirschen', 'bild:kirsche', _o, ['kirsche', 'süßkirschen', 'sauerkirschen', 'weichseln']),
    Grundartikel('Pfirsiche', 'bild:pfirsich', _o, ['pfirsich', 'plattpfirsiche', 'weinbergpfirsiche']),
    Grundartikel('Nektarinen', 'bild:pfirsich', _o, ['nektarine']),
    Grundartikel('Aprikosen', 'bild:pfirsich', _o, ['aprikose', 'marillen', 'marille']),
    Grundartikel('Pflaumen', 'bild:pflaume', _o, ['pflaume', 'zwetschgen', 'zwetschge', 'zwetschen', 'mirabellen', 'zwetschken']),
    Grundartikel('Kiwis', 'bild:kiwi', _o, ['kiwi']),
    Grundartikel('Ananas', 'bild:ananas', _o),
    Grundartikel('Mango', 'bild:mango', _o, ['mangos']),
    Grundartikel('Papaya', 'bild:exotische-fruechte', _o),
    Grundartikel('Maracuja', 'bild:exotische-fruechte', _o, ['passionsfrucht', 'physalis', 'litschi', 'sternfrucht', 'drachenfrucht', 'kaktusfeige']),
    Grundartikel('Kaki', 'bild:exotische-fruechte', _o, ['kakis', 'sharon', 'sharonfrucht']),
    Grundartikel('Melone', 'bild:honigmelone', _o, ['honigmelone', 'galiamelone', 'cantaloupe', 'melonen']),
    Grundartikel('Wassermelone', 'bild:wassermelone', _o, ['wassermelonen']),
    Grundartikel('Avocado', 'bild:avocado', _o, ['avocados']),
    Grundartikel('Granatapfel', 'bild:granatapfel', _o, ['granatäpfel']),
    Grundartikel('Quitten', 'bild:birne', _o, ['quitte']),
    Grundartikel('Feigen', 'bild:exotische-fruechte', _o, ['feige']),
    Grundartikel('Datteln', 'bild:trockenfruechte', _o, ['dattel', 'medjool']),
    Grundartikel('Kokosnuss', 'bild:exotische-fruechte', _o, ['kokosnüsse']),
    Grundartikel('Rhabarber', 'bild:rhabarber', _o),
    Grundartikel('Maronen', 'bild:nussmischung', _o, ['maroni', 'esskastanien', 'kastanien']),
    Grundartikel('Obst', 'bild:gruppe-obst-gemuese', _o, ['früchte', 'frisches obst']),
    Grundartikel('Obstsalat', 'bild:gruppe-obst-gemuese', _o, ['fruchtsalat']),
    // ── Gemüse ────────────────────────────────────────────────────────────────
    Grundartikel('Kartoffeln', 'bild:kartoffel', _o, ['kartoffel', 'erdäpfel', 'drillinge', 'speisekartoffeln', 'festkochende kartoffeln', 'mehlige kartoffeln', 'ofenkartoffeln']),
    Grundartikel('Süßkartoffeln', 'bild:suesskartoffel', _o, ['süßkartoffel', 'batate']),
    Grundartikel('Zwiebeln', 'bild:zwiebel', _o, ['zwiebel', 'gemüsezwiebel']),
    Grundartikel('Rote Zwiebeln', 'bild:zwiebel-rot', _o, ['rote zwiebel']),
    Grundartikel('Schalotten', 'bild:zwiebel', _o, ['schalotte']),
    Grundartikel('Frühlingszwiebeln', 'bild:fruehlingszwiebel', _o, ['lauchzwiebeln', 'frühlingszwiebel', 'lauchzwiebel']),
    Grundartikel('Knoblauch', 'bild:knoblauch', _o, ['knoblauchzehen', 'knoblauchknolle']),
    Grundartikel('Ingwer', 'bild:ingwer', _o, ['ingwerknolle', 'kurkumawurzel']),
    Grundartikel('Möhren', 'bild:moehre', _o, ['möhre', 'karotten', 'karotte', 'mohrrüben', 'gelbe rüben', 'bundmöhren']),
    Grundartikel('Tomaten', 'bild:tomate', _o, ['tomate', 'rispentomaten', 'fleischtomaten', 'romatomaten', 'strauchtomaten', 'paradeiser']),
    Grundartikel('Cherrytomaten', 'bild:tomate', _o, ['cocktailtomaten', 'kirschtomaten', 'datteltomaten', 'snacktomaten']),
    Grundartikel('Gurke', 'bild:gurke', _o, ['gurken', 'salatgurke', 'minigurken', 'snackgurken', 'schlangengurke']),
    Grundartikel('Einlegegurken', 'bild:gurke', _o, ['einmachgurken']),
    Grundartikel('Paprika', 'bild:paprika', _o, ['paprikaschote', 'paprikaschoten', 'rote paprika', 'gelbe paprika', 'grüne paprika']),
    Grundartikel('Spitzpaprika', 'bild:paprika', _o, ['minipaprika', 'snackpaprika']),
    Grundartikel('Zucchini', 'bild:zucchini', _o, ['zucchetti']),
    Grundartikel('Aubergine', 'bild:aubergine', _o, ['auberginen', 'melanzani']),
    Grundartikel('Brokkoli', 'bild:brokkoli', _o, ['broccoli']),
    Grundartikel('Blumenkohl', 'bild:blumenkohl', _o, ['karfiol']),
    Grundartikel('Romanesco', 'bild:kohlroeschen', _o),
    Grundartikel('Rosenkohl', 'bild:kohl', _o, ['kohlsprossen']),
    Grundartikel('Weißkohl', 'bild:kohl', _o, ['kohl', 'weißkraut', 'krautkopf']),
    Grundartikel('Spitzkohl', 'bild:kohl', _o),
    Grundartikel('Rotkohl', 'bild:rotkohl', _o, ['blaukraut', 'rotkraut', 'apfelrotkohl']),
    Grundartikel('Chinakohl', 'bild:kohl', _o),
    Grundartikel('Wirsing', 'bild:kohl', _o, ['wirsingkohl']),
    Grundartikel('Grünkohl', 'bild:blattgemuese', _o, ['braunkohl']),
    Grundartikel('Schwarzkohl', 'bild:blattgemuese', _o, ['palmkohl']),
    Grundartikel('Kohlrabi', 'bild:kohlrabi', _o),
    Grundartikel('Steckrübe', 'bild:wurzelgemuese', _o, ['steckrüben', 'kohlrübe']),
    Grundartikel('Lauch', 'bild:lauch', _o, ['porree', 'lauchstange']),
    Grundartikel('Sellerie', 'bild:sellerie', _o, ['knollensellerie', 'sellerieknolle']),
    Grundartikel('Staudensellerie', 'bild:stangengemuese', _o, ['stangensellerie', 'bleichsellerie']),
    Grundartikel('Fenchel', 'bild:gruppe-obst-gemuese', _o, ['fenchelknolle']),
    Grundartikel('Spinat', 'bild:spinat', _o, ['babyspinat', 'blattspinat', 'frischer spinat']),
    Grundartikel('Mangold', 'bild:blattgemuese', _o),
    Grundartikel('Artischocken', 'bild:gruppe-obst-gemuese', _o, ['artischocke']),
    Grundartikel('Schwarzwurzeln', 'bild:gruppe-obst-gemuese', _o, ['schwarzwurzel']),
    Grundartikel('Topinambur', 'bild:gruppe-obst-gemuese', _o),
    Grundartikel('Okraschoten', 'bild:gruppe-obst-gemuese', _o, ['okra']),
    Grundartikel('Salat', 'bild:salat', _o, ['blattsalat', 'pflücksalat', 'salatmischung', 'salatmix', 'grüner salat', 'lollo rosso', 'lollo bionda', 'batavia']),
    Grundartikel('Kopfsalat', 'bild:salat', _o, ['häuptelsalat']),
    Grundartikel('Eisbergsalat', 'bild:salat', _o, ['eisberg']),
    Grundartikel('Feldsalat', 'bild:blattgemuese', _o, ['vogerlsalat', 'rapunzel', 'ackersalat', 'nüsslisalat']),
    Grundartikel('Rucola', 'bild:blattgemuese', _o, ['rauke']),
    Grundartikel('Romanasalat', 'bild:salat', _o, ['römersalat', 'salatherzen', 'romanaherzen']),
    Grundartikel('Endiviensalat', 'bild:salat', _o, ['endivie', 'endivien', 'frisée']),
    Grundartikel('Radicchio', 'bild:salat', _o),
    Grundartikel('Chicorée', 'bild:salat', _o),
    Grundartikel('Champignons', 'bild:pilze', _o, ['champignon', 'braune champignons']),
    Grundartikel('Pilze', 'bild:pilze', _o, ['pilz', 'waldpilze', 'mischpilze', 'austernpilze', 'kräuterseitlinge', 'seitlinge']),
    Grundartikel('Pfifferlinge', 'bild:pilze', _o, ['pfifferling', 'eierschwammerl']),
    Grundartikel('Steinpilze', 'bild:pilze', _o, ['steinpilz', 'herrenpilze']),
    Grundartikel('Mais', 'bild:mais', _o, ['maiskolben', 'zuckermais']),
    Grundartikel('Erbsen', 'bild:erbsen', _o, ['erbse', 'zuckererbsen']),
    Grundartikel('Zuckerschoten', 'bild:erbsen', _o, ['kaiserschoten']),
    Grundartikel('Bohnen', 'bild:gruene-bohnen', _o, ['grüne bohnen', 'buschbohnen', 'brechbohnen', 'stangenbohnen', 'fisolen', 'prinzessbohnen']),
    Grundartikel('Edamame', 'bild:erbsen', _o),
    Grundartikel('Kürbis', 'bild:kuerbis', _o, ['hokkaido', 'butternut', 'hokkaidokürbis', 'butternutkürbis']),
    Grundartikel('Rote Bete', 'bild:rote-bete', _o, ['rote beete', 'rote rübe', 'rote rüben', 'rande']),
    Grundartikel('Radieschen', 'bild:radieschen', _o),
    Grundartikel('Rettich', 'bild:wurzelgemuese', _o, ['radi', 'daikon']),
    Grundartikel('Pastinaken', 'bild:wurzelgemuese', _o, ['pastinake', 'petersilienwurzel', 'wurzelpetersilie']),
    Grundartikel('Meerrettich', 'bild:wurzelgemuese', _o, ['kren', 'tafelmeerrettich', 'sahnemeerrettich']),
    Grundartikel('Spargel', 'bild:spargel', _o, ['weißer spargel', 'grüner spargel']),
    Grundartikel('Bärlauch', 'bild:blattgemuese', _o),
    Grundartikel('Chili', 'bild:chili', _o, ['chilischoten', 'chilischote', 'jalapenos', 'frische peperoni', 'jalapeño']),
    Grundartikel('Petersilie', 'bild:kraeutertopf', _o),
    Grundartikel('Schnittlauch', 'bild:kraeutertopf', _o),
    Grundartikel('Basilikum', 'bild:kraeutertopf', _o),
    Grundartikel('Dill', 'bild:kraeutertopf', _o),
    Grundartikel('Koriander', 'bild:kraeutertopf', _o),
    Grundartikel('Minze', 'bild:kraeutertopf', _o, ['pfefferminze']),
    Grundartikel('Salbei', 'bild:kraeutertopf', _o),
    Grundartikel('Kresse', 'bild:kraeutertopf', _o, ['gartenkresse']),
    Grundartikel('Kräuter', 'bild:kraeutertopf', _o, ['frische kräuter', 'kräutertopf', 'zitronenmelisse', 'estragon', 'kerbel', 'liebstöckel']),
    Grundartikel('Sprossen', 'bild:gruppe-obst-gemuese', _o, ['sojasprossen', 'mungobohnensprossen', 'keimlinge']),
    Grundartikel('Suppengrün', 'bild:gruppe-obst-gemuese', _o, ['suppengemüse', 'wurzelgemüse']),
    Grundartikel('Gemüse', 'bild:gruppe-obst-gemuese', _o, ['frisches gemüse', 'wokgemüse', 'grillgemüse']),
    // ── Brot & Backwaren ──────────────────────────────────────────────────────
    Grundartikel('Brot', 'bild:brotlaib', _b, ['bauernbrot', 'landbrot', 'steinofenbrot', 'eiweißbrot']),
    Grundartikel('Vollkornbrot', 'bild:brotlaib', _b, ['körnerbrot', 'mehrkornbrot', 'sonnenblumenkernbrot']),
    Grundartikel('Mischbrot', 'bild:brotlaib', _b, ['graubrot', 'weizenmischbrot', 'roggenmischbrot']),
    Grundartikel('Roggenbrot', 'bild:brotlaib', _b, ['schwarzbrot']),
    Grundartikel('Dinkelbrot', 'bild:brotlaib', _b),
    Grundartikel('Weißbrot', 'bild:toast', _b, ['kastenweißbrot', 'stuten', 'kastenstuten']),
    Grundartikel('Pumpernickel', 'bild:brotlaib', _b),
    Grundartikel('Glutenfreies Brot', 'bild:brotlaib', _b, ['glutenfrei']),
    Grundartikel('Toast', 'bild:toast', _b, ['toastbrot', 'buttertoast', 'vollkorntoast']),
    Grundartikel('Sandwichtoast', 'bild:toast', _b, ['sandwichbrot', 'amerikanischer toast']),
    Grundartikel('Toastbrötchen', 'bild:broetchen', _b, ['toasties', 'english muffins']),
    Grundartikel('Brötchen', 'bild:broetchen', _b, ['semmeln', 'semmel', 'schrippen', 'weckle', 'wecken', 'kaisersemmeln', 'körnerbrötchen', 'mehrkornbrötchen']),
    Grundartikel('Aufbackbrötchen', 'bild:broetchen', _b, ['brötchen zum aufbacken', 'fertigbackbrötchen', 'sonntagsbrötchen']),
    Grundartikel('Milchbrötchen', 'bild:broetchen', _b, ['rosinenbrötchen', 'schokobrötchen']),
    Grundartikel('Burgerbrötchen', 'bild:broetchen', _b, ['hamburgerbrötchen', 'burger buns', 'buns']),
    Grundartikel('Hotdog-Brötchen', 'bild:broetchen', _b, ['hot dog brötchen', 'hotdogbrötchen']),
    Grundartikel('Baguette', 'bild:baguette', _b, ['aufbackbaguette', 'flute']),
    Grundartikel('Kräuterbaguette', 'bild:baguette', _b, ['knoblauchbaguette', 'kräuterbutterbaguette']),
    Grundartikel('Ciabatta', 'bild:baguette', _b, ['ciabattabrot']),
    Grundartikel('Croissants', 'bild:croissant', _b, ['croissant', 'buttercroissant', 'hörnchen', 'kipferl', 'schokocroissant']),
    Grundartikel('Brezeln', 'bild:brezel', _b, ['brezel', 'laugenbrezel', 'brezn', 'breze']),
    Grundartikel('Laugengebäck', 'bild:brezel', _b, ['laugenbrötchen', 'laugenstangen', 'laugenstange']),
    Grundartikel('Bagels', 'bild:bagel', _b, ['bagel']),
    Grundartikel('Knäckebrot', 'bild:knaeckebrot', _b, ['wasa', 'filinchen']),
    Grundartikel('Reiswaffeln', 'bild:knaeckebrot', _b, ['maiswaffeln']),
    Grundartikel('Zwieback', 'bild:toast', _b),
    Grundartikel('Wraps', 'bild:fladen', _b, ['tortillas', 'tortilla', 'tortillafladen', 'weizentortillas']),
    Grundartikel('Taco-Shells', 'bild:fladen', _b, ['tacos', 'taco shells', 'tacoschalen']),
    Grundartikel('Fladenbrot', 'bild:fladen', _b, ['pita', 'pitabrot', 'dönerbrot']),
    Grundartikel('Pinsa', 'bild:fladen', _b, ['pinsateig', 'focaccia']),
    Grundartikel('Pizzateig', 'bild:teigrolle', _b, ['pizzaboden']),
    Grundartikel('Flammkuchenteig', 'bild:teigrolle', _b, ['flammkuchenboden']),
    Grundartikel('Blätterteig', 'bild:teigrolle', _b, ['plunderteig']),
    Grundartikel('Kuchenteig', 'bild:teigrolle', _b, ['mürbeteig', 'hefeteig', 'quicheteig', 'strudelteig', 'plätzchenteig', 'croissantteig']),
    Grundartikel('Tortenboden', 'bild:kuchen', _b, ['tortenböden', 'biskuitboden', 'obstboden', 'tortelettes']),
    Grundartikel('Kuchen', 'bild:kuchen', _b, ['marmorkuchen', 'zitronenkuchen', 'blechkuchen', 'käsekuchen', 'streuselkuchen', 'rührkuchen', 'apfelkuchen', 'gugelhupf']),
    Grundartikel('Torte', 'bild:kuchen', _b, ['geburtstagstorte', 'sahnetorte']),
    Grundartikel('Muffins', 'bild:suesses-gebaeck', _b, ['muffin', 'brownies', 'cupcakes']),
    Grundartikel('Donuts', 'bild:suesses-gebaeck', _b, ['donut']),
    Grundartikel('Berliner', 'bild:suesses-gebaeck', _b, ['krapfen', 'pfannkuchen berliner', 'kreppel']),
    Grundartikel('Süße Teilchen', 'bild:suesses-gebaeck', _b, ['teilchen', 'plunder', 'zimtschnecken', 'nussecken', 'franzbrötchen', 'puddingbrezel']),
    Grundartikel('Hefezopf', 'bild:suesses-gebaeck', _b, ['brioche', 'zopf', 'osterbrot', 'rosinenstuten']),
    Grundartikel('Löffelbiskuits', 'bild:kekse', _b, ['löffelbiskuit']),
    Grundartikel('Paniermehl', 'bild:paniermehl', _b, ['semmelbrösel']),
    Grundartikel('Croûtons', 'bild:paniermehl', _b, ['backerbsen']),
    // ── Molkerei & Eier ───────────────────────────────────────────────────────
    Grundartikel('Milch', 'bild:milch', _m, ['vollmilch', 'h-milch', 'frischmilch', 'haltbare milch', 'weidemilch', 'heumilch']),
    Grundartikel('Fettarme Milch', 'bild:milch', _m, ['milch fettarm', 'magermilch']),
    Grundartikel('Laktosefreie Milch', 'bild:milch', _m, ['laktosefrei', 'minus l']),
    Grundartikel('Hafermilch', 'bild:pflanzenmilch', _m, ['haferdrink', 'pflanzendrink', 'pflanzenmilch', 'oatly']),
    Grundartikel('Mandelmilch', 'bild:pflanzenmilch', _m, ['mandeldrink']),
    Grundartikel('Sojamilch', 'bild:pflanzenmilch', _m, ['sojadrink', 'reisdrink', 'reismilch', 'erbsendrink']),
    Grundartikel('Milchshake', 'bild:milchgetraenk', _m, ['milchmischgetränk', 'bananenmilch', 'erdbeermilch', 'vanillemilch', 'müllermilch']),
    Grundartikel('Kakaodrink', 'bild:milchgetraenk', _m, ['schokomilch', 'trinkkakao']),
    Grundartikel('Eiskaffee', 'bild:milchgetraenk', _m, ['kaffeedrink', 'latte macchiato becher']),
    Grundartikel('Butter', 'bild:butter', _m, ['süßrahmbutter', 'markenbutter', 'sauerrahmbutter', 'weidebutter']),
    Grundartikel('Kräuterbutter', 'bild:butter', _m, ['knoblauchbutter']),
    Grundartikel('Margarine', 'bild:margarine', _m, ['pflanzenmargarine', 'backmargarine', 'halbfettmargarine']),
    Grundartikel('Butterschmalz', 'bild:margarine', _m, ['bratfett', 'pflanzenfett', 'kokosfett']),
    Grundartikel('Schmalz', 'bild:margarine', _m, ['schweineschmalz', 'griebenschmalz', 'gänseschmalz']),
    Grundartikel('Eier', 'bild:eier', _m, ['ei', 'freilandeier', 'bio eier', 'hühnereier']),
    Grundartikel('Gekochte Eier', 'bild:eier', _m, ['bunte eier', 'brotzeiteier', 'ostereier']),
    Grundartikel('Käse', 'bild:kaese', _m, ['käsescheiben', 'scheibenkäse', 'käseaufschnitt', 'schnittkäse', 'käse am stück']),
    Grundartikel('Gouda', 'bild:schnittkaese', _m, ['goudascheiben']),
    Grundartikel('Emmentaler', 'bild:kaese', _m, ['schweizer käse']),
    Grundartikel('Edamer', 'bild:schnittkaese', _m),
    Grundartikel('Butterkäse', 'bild:schnittkaese', _m),
    Grundartikel('Tilsiter', 'bild:schnittkaese', _m, ['havarti']),
    Grundartikel('Maasdamer', 'bild:kaese', _m, ['leerdammer']),
    Grundartikel('Bergkäse', 'bild:schnittkaese', _m, ['gruyère', 'appenzeller', 'greyerzer', 'comté']),
    Grundartikel('Cheddar', 'bild:schnittkaese', _m, ['cheddarscheiben']),
    Grundartikel('Reibekäse', 'bild:reibekaese', _m, ['geriebener käse', 'streukäse', 'pizzakäse', 'käse gerieben', 'gratinkäse']),
    Grundartikel('Schmelzkäse', 'bild:schnittkaese', _m, ['scheibletten', 'toastkäse', 'schmelzkäsescheiben', 'burgerkäse']),
    Grundartikel('Raclettekäse', 'bild:schnittkaese', _m, ['raclette']),
    Grundartikel('Käsefondue', 'bild:schnittkaese', _m, ['fondue']),
    Grundartikel('Grillkäse', 'bild:weisser-kaese', _m, ['ofenkäse', 'backcamembert', 'backkäse']),
    Grundartikel('Parmesan', 'bild:schnittkaese', _m, ['grana padano', 'pecorino', 'parmigiano']),
    Grundartikel('Mozzarella', 'bild:weisser-kaese', _m, ['burrata', 'mozzarella kugel', 'büffelmozzarella']),
    Grundartikel('Feta', 'bild:weisser-kaese', _m, ['schafskäse', 'hirtenkäse', 'salatkäse', 'balkankäse']),
    Grundartikel('Frischkäse', 'bild:frischkaese', _m, ['philadelphia', 'kräuterfrischkäse', 'buko']),
    Grundartikel('Hüttenkäse', 'bild:frischkaese', _m, ['körniger frischkäse', 'cottage cheese']),
    Grundartikel('Mascarpone', 'bild:frischkaese', _m),
    Grundartikel('Ricotta', 'bild:frischkaese', _m),
    Grundartikel('Camembert', 'bild:weichkaese', _m, ['brie', 'weichkäse', 'limburger', 'romadur']),
    Grundartikel('Blauschimmelkäse', 'bild:weichkaese', _m, ['gorgonzola', 'roquefort', 'blauschimmel']),
    Grundartikel('Ziegenkäse', 'bild:weichkaese', _m, ['ziegenfrischkäse']),
    Grundartikel('Harzer Käse', 'bild:weichkaese', _m, ['handkäse', 'harzer']),
    Grundartikel('Obazda', 'bild:frischkaese', _m, ['obatzter']),
    Grundartikel('Veganer Käse', 'bild:schnittkaese', _m, ['käseersatz']),
    Grundartikel('Quark', 'bild:naturjoghurt', _m, ['magerquark', 'speisequark', 'topfen', 'sahnequark', 'schichtkäse']),
    Grundartikel('Kräuterquark', 'bild:frischkaese', _m, ['tzatziki', 'zaziki', 'sour cream']),
    Grundartikel('Fruchtquark', 'bild:joghurt', _m, ['fruchtzwerge', 'quarkspeise']),
    Grundartikel('Skyr', 'bild:naturjoghurt', _m),
    Grundartikel('Joghurt', 'bild:joghurt', _m, ['naturjoghurt', 'jogurt', 'vanillejoghurt', 'bio joghurt']),
    Grundartikel('Griechischer Joghurt', 'bild:naturjoghurt', _m, ['sahnejoghurt', 'joghurt griechische art']),
    Grundartikel('Fruchtjoghurt', 'bild:joghurt', _m, ['erdbeerjoghurt', 'kirschjoghurt']),
    Grundartikel('Trinkjoghurt', 'bild:joghurt', _m, ['actimel', 'joghurtdrink', 'probiotischer drink']),
    Grundartikel('Veganer Joghurt', 'bild:naturjoghurt', _m, ['sojajoghurt', 'kokosjoghurt', 'haferjoghurt']),
    Grundartikel('Sahne', 'bild:sahne', _m, ['schlagsahne', 'obers', 'schlagobers', 'süße sahne', 'rahm']),
    Grundartikel('Kochsahne', 'bild:sahne', _m, ['cremefine', 'kochcreme', 'hafersahne', 'hafer cuisine', 'sojasahne']),
    Grundartikel('Sprühsahne', 'bild:sahne', _m, ['sahne aus der dose']),
    Grundartikel('Schmand', 'bild:schmand', _m),
    Grundartikel('Saure Sahne', 'bild:schmand', _m, ['sauerrahm']),
    Grundartikel('Crème fraîche', 'bild:schmand', _m, ['crème légère']),
    Grundartikel('Pudding', 'bild:pudding', _m, ['schokopudding', 'vanillepudding', 'puddingbecher', 'wackelpudding', 'götterspeise']),
    Grundartikel('Grießpudding', 'bild:pudding', _m, ['grießbrei becher']),
    Grundartikel('Dessert', 'bild:pudding', _m, ['mousse au chocolat', 'tiramisu', 'panna cotta', 'rote grütze', 'nachtisch']),
    Grundartikel('Milchreis', 'bild:pudding', _m, ['milchreis becher']),
    Grundartikel('Buttermilch', 'bild:milch', _m, ['dickmilch', 'sauermilch']),
    Grundartikel('Kefir', 'bild:milch', _m, ['ayran']),
    Grundartikel('Kaffeesahne', 'bild:sahne', _m, ['kondensmilch', 'kaffeeweißer', 'dosenmilch', 'kaffeemilch']),
    Grundartikel('Milchschnitte', 'bild:riegel', _m, ['kinder pingui', 'milchsnack']),
    // ── Fleisch allgemein und Rind ────────────────────────────────────────────
    Grundartikel('Fleisch', 'bild:steak', _f, ['suppenknochen', 'markknochen', 'fleischpaket']),
    Grundartikel('Grillfleisch', 'bild:kotelett', _f, ['grillplatte', 'grillteller', 'grillfackeln']),
    Grundartikel('Rindfleisch', 'bild:steak', _f, ['rind', 'rindersuppenfleisch', 'kochfleisch']),
    Grundartikel('Hackfleisch', 'bild:hackfleisch', _f, ['hack', 'gehacktes', 'gemischtes hack', 'hackfleisch gemischt', 'faschiertes', 'bratwurstbrät', 'brät']),
    Grundartikel('Rinderhack', 'bild:hackfleisch', _f, ['rinderhackfleisch', 'rindergehacktes', 'beefsteakhack']),
    Grundartikel('Schweinehack', 'bild:hackfleisch', _f, ['schweinehackfleisch', 'mett', 'hackepeter', 'thüringer mett']),
    Grundartikel('Tatar', 'bild:hackfleisch', _f, ['tartar', 'schabefleisch']),
    Grundartikel('Steak', 'bild:steak', _f, ['rindersteak', 'rindersteaks', 'hüftsteak', 'minutensteak', 't-bone-steak', 'flanksteak', 'flank steak']),
    Grundartikel('Rumpsteak', 'bild:steak', _f, ['roastbeef', 'beiried']),
    Grundartikel('Entrecôte', 'bild:steak', _f, ['ribeye', 'rib eye', 'ribeyesteak']),
    Grundartikel('Rinderfilet', 'bild:steak', _f, ['filetsteak', 'rinderlende']),
    Grundartikel('Rinderhüfte', 'bild:steak', _f, ['rinderkeule', 'rinderoberschale']),
    Grundartikel('Gulasch', 'bild:gulasch', _f, ['rindergulasch', 'gulaschfleisch', 'schweinegulasch', 'gulasch gemischt']),
    Grundartikel('Rouladen', 'bild:braten', _f, ['roulade', 'rinderrouladen', 'rinderroulade']),
    Grundartikel('Geschnetzeltes', 'bild:gulasch', _f, ['schweinegeschnetzeltes', 'rindergeschnetzeltes', 'rinderstreifen', 'gyros', 'gyrosfleisch']),
    Grundartikel('Rinderbraten', 'bild:braten', _f, ['schmorbraten', 'bratenfleisch', 'falsches filet', 'bürgermeisterstück', 'rinderschulter']),
    Grundartikel('Sauerbraten', 'bild:braten', _f),
    Grundartikel('Tafelspitz', 'bild:braten', _f),
    Grundartikel('Suppenfleisch', 'bild:gulasch', _f, ['beinscheibe', 'beinscheiben', 'rinderbrust', 'brustkern', 'querrippe', 'ochsenbein', 'ochsenschwanz']),
    Grundartikel('Rinderbäckchen', 'bild:braten', _f, ['ochsenbacken', 'schweinebäckchen']),
    Grundartikel('Kalbfleisch', 'bild:steak', _f, ['kalb', 'kalbsschnitzel', 'kalbsbraten', 'kalbshaxe', 'ossobuco']),
    Grundartikel('Lammfleisch', 'bild:kotelett', _f, ['lamm', 'lammkeule', 'lammkoteletts', 'lammfilet', 'lammrücken', 'lammlachse', 'hammelfleisch']),
    // ── Schwein ───────────────────────────────────────────────────────────────
    Grundartikel('Schweinefleisch', 'bild:kotelett', _f, ['schwein', 'schweineschulter']),
    Grundartikel('Schnitzel', 'bild:schnitzel', _f, ['schweineschnitzel', 'schnitzelfleisch', 'wiener schnitzel', 'paniertes schnitzel', 'jägerschnitzel']),
    Grundartikel('Cordon bleu', 'bild:schnitzel', _f, ['cordon bleus']),
    Grundartikel('Kotelett', 'bild:kotelett', _f, ['koteletts', 'schweinekotelett', 'stielkotelett']),
    Grundartikel('Nackensteak', 'bild:kotelett', _f, ['nackensteaks', 'schweinesteak', 'schweinenackensteak', 'holzfällersteak', 'schweinerückensteak']),
    Grundartikel('Schweinefilet', 'bild:kotelett', _f, ['schweinelende', 'lende', 'lendchen', 'schweinemedaillons']),
    Grundartikel('Schweinelachs', 'bild:kotelett', _f, ['schweinelachse', 'lachsbraten', 'lummerbraten', 'lummer']),
    Grundartikel('Schweinebraten', 'bild:braten', _f, ['krustenbraten', 'schweinenacken', 'nackenbraten', 'rollbraten', 'schweinsbraten', 'schulterbraten', 'braten']),
    Grundartikel('Spanferkel', 'bild:braten', _f),
    Grundartikel('Schweinebauch', 'bild:speck', _f, ['bauchfleisch', 'bauchspeck', 'bauchscheiben', 'grillbauch', 'wammerl']),
    Grundartikel('Spareribs', 'bild:kotelett', _f, ['rippchen', 'schälrippchen', 'leiterchen', 'schweinerippchen', 'spare ribs']),
    Grundartikel('Pulled Pork', 'bild:gulasch', _f, ['pulled beef', 'pulled chicken']),
    Grundartikel('Eisbein', 'bild:braten', _f, ['haxe', 'schweinshaxe', 'schweinehaxe', 'grillhaxe', 'stelze', 'surhaxe']),
    Grundartikel('Kasseler', 'bild:braten', _f, ['kassler', 'kasslerbraten', 'kasseler nacken', 'kasseler kotelett', 'selchkaree', 'rauchfleisch']),
    Grundartikel('Leber', 'bild:gruppe-fleisch-fisch-veggie', _f, ['rinderleber', 'schweineleber', 'kalbsleber', 'hähnchenleber', 'geflügelleber', 'putenleber']),
    Grundartikel('Innereien', 'bild:gruppe-fleisch-fisch-veggie', _f, ['nieren', 'hähnchenherzen', 'rinderzunge', 'kutteln', 'schweineohren', 'hühnermägen']),
    Grundartikel('Kaninchen', 'bild:gruppe-fleisch-fisch-veggie', _f, ['kaninchenfleisch', 'hase']),
    Grundartikel('Wildfleisch', 'bild:steak', _f, ['wild', 'reh', 'hirsch', 'wildschwein', 'wildgulasch', 'rehrücken', 'hirschgulasch', 'rehkeule']),
    // ── Geflügel ──────────────────────────────────────────────────────────────
    Grundartikel('Hähnchen', 'bild:haehnchen', _f, ['hühnchen', 'huhn', 'hähnchenfleisch', 'hendl', 'chicken', 'ganzes hähnchen', 'brathähnchen', 'grillhähnchen', 'poulet']),
    Grundartikel('Hähnchenbrust', 'bild:haehnchenbrust', _f, ['hähnchenbrustfilet', 'hühnerbrust', 'hähnchenfilet', 'hähnchenschnitzel', 'hähnchen-innenfilet', 'hähnchengeschnetzeltes']),
    Grundartikel('Hähnchenschenkel', 'bild:haehnchen', _f, ['hähnchenkeule', 'hähnchenkeulen', 'hähnchenunterkeule', 'hühnerschenkel', 'drumsticks']),
    Grundartikel('Hähnchenflügel', 'bild:haehnchen', _f, ['chicken wings', 'wings', 'chickenwings']),
    Grundartikel('Chicken Nuggets', 'bild:frikadellen', _f, ['nuggets', 'hähnchennuggets', 'backhendl']),
    Grundartikel('Suppenhuhn', 'bild:haehnchen', _f, ['suppenhühner', 'hühnerklein']),
    Grundartikel('Putenfleisch', 'bild:haehnchen', _f, ['pute', 'putenbraten', 'truthahn', 'putenkeule', 'putenoberkeule']),
    Grundartikel('Putenbrust', 'bild:haehnchen', _f, ['putenbrustfilet', 'putenfilet']),
    Grundartikel('Putenschnitzel', 'bild:haehnchen', _f, ['putensteak', 'putengeschnetzeltes', 'truthahnschnitzel']),
    Grundartikel('Ente', 'bild:haehnchen', _f, ['entenbrust', 'entenkeule', 'entenkeulen', 'barbarie-ente', 'barbarieente', 'flugente']),
    Grundartikel('Gans', 'bild:haehnchen', _f, ['gänsebrust', 'gänsekeule', 'gänsekeulen', 'weihnachtsgans', 'martinsgans', 'gänse']),
    Grundartikel('Geflügel', 'bild:haehnchen', _f, ['wachteln', 'perlhuhn']),
    // ── Zubereitetes Fleisch ──────────────────────────────────────────────────
    Grundartikel('Frikadellen', 'bild:frikadellen', _f, ['frikadelle', 'buletten', 'bulette', 'fleischpflanzerl', 'fleischküchle', 'fleischlaberl', 'klopse', 'königsberger klopse', 'fleischbällchen', 'hackbällchen', 'köttbullar']),
    Grundartikel('Burger-Patties', 'bild:frikadellen', _f, ['burgerpatties', 'burger patties', 'patties', 'hamburger', 'burger', 'burgerfleisch']),
    Grundartikel('Cevapcici', 'bild:frikadellen', _f, ['köfte']),
    Grundartikel('Hackbraten', 'bild:braten', _f, ['falscher hase']),
    Grundartikel('Schaschlik', 'bild:gruppe-fleisch-fisch-veggie', _f, ['fleischspieße', 'grillspieße', 'hähnchenspieße', 'spieße', 'schaschlikspieße']),
    Grundartikel('Dönerfleisch', 'bild:gulasch', _f, ['döner', 'kebab', 'hähnchendöner', 'kebap']),
    Grundartikel('Leberkäse', 'bild:aufschnitt', _f, ['fleischkäse', 'leberkäs', 'backleberkäse']),
    Grundartikel('Leberknödel', 'bild:frikadellen', _f, ['leberspätzle', 'markklößchen', 'fleischklößchen', 'grießklößchen', 'suppenklößchen', 'suppeneinlage']),
    // ── Wurst & Schinken ──────────────────────────────────────────────────────
    Grundartikel('Aufschnitt', 'bild:aufschnitt', _f, ['wurst', 'wurstaufschnitt', 'geflügelwurst', 'putenaufschnitt', 'wurstwaren']),
    Grundartikel('Würstchen', 'bild:wuerstchen', _f, ['wiener', 'wiener würstchen', 'frankfurter', 'saitenwürstchen', 'cocktailwürstchen', 'hotdog-würstchen', 'geflügelwürstchen']),
    Grundartikel('Bockwurst', 'bild:wuerstchen', _f, ['bockwürste', 'knackwurst', 'knacker', 'regensburger', 'debreziner']),
    Grundartikel('Bratwurst', 'bild:wuerstchen', _f, ['bratwürste', 'rostbratwurst', 'grillwurst', 'grillwürstchen', 'thüringer', 'merguez', 'salsiccia', 'bratwurstschnecke']),
    Grundartikel('Nürnberger Rostbratwürstchen', 'bild:wuerstchen', _f, ['nürnberger', 'rostbratwürstchen', 'nürnberger würstchen']),
    Grundartikel('Currywurst', 'bild:wuerstchen', _f),
    Grundartikel('Weißwurst', 'bild:wuerstchen', _f, ['weißwürste', 'wollwurst']),
    Grundartikel('Fleischwurst', 'bild:aufschnitt', _f, ['lyoner', 'schinkenwurst', 'stadtwurst', 'gelbwurst', 'kinderwurst']),
    Grundartikel('Mortadella', 'bild:aufschnitt', _f, ['bierschinken', 'jagdwurst', 'bierwurst', 'krakauer aufschnitt']),
    Grundartikel('Krakauer', 'bild:wuerstchen', _f, ['käsekrainer', 'käsegriller', 'polnische', 'brühpolnische']),
    Grundartikel('Salami', 'bild:salami', _f, ['cervelatwurst', 'schlackwurst', 'plockwurst', 'salamischeiben', 'salamiaufschnitt']),
    Grundartikel('Chorizo', 'bild:salami', _f, ['pepperoniwurst', 'peperonisalami']),
    Grundartikel('Minisalami', 'bild:salami', _f, ['salamisticks', 'bifi', 'landjäger', 'cabanossi', 'kaminwurzen', 'pfefferbeißer', 'wurstsnack', 'beef jerky', 'trockenfleisch']),
    Grundartikel('Mettwurst', 'bild:streichwurst', _f, ['mettenden', 'mettwürstchen', 'zwiebelmettwurst', 'streichmettwurst', 'ahle wurst']),
    Grundartikel('Teewurst', 'bild:streichwurst', _f),
    Grundartikel('Leberwurst', 'bild:streichwurst', _f, ['leberwürste', 'geflügelleberwurst', 'pfälzer leberwurst', 'kalbsleberwurst']),
    Grundartikel('Blutwurst', 'bild:streichwurst', _f, ['rotwurst', 'blunze', 'blunzn', 'grützwurst', 'zungenwurst']),
    Grundartikel('Pastete', 'bild:streichwurst', _f, ['leberpastete', 'rillettes']),
    Grundartikel('Sülze', 'bild:streichwurst', _f, ['presskopf', 'schwartenmagen', 'corned beef', 'presswurst', 'aspik']),
    Grundartikel('Schinken', 'bild:schinken', _f, ['kochschinken', 'schinkenscheiben', 'gekochter schinken', 'putenschinken', 'putenbrustaufschnitt', 'hähnchenbrustaufschnitt', 'schwarzwälder schinken', 'katenschinken', 'rohschinken', 'lachsschinken']),
    Grundartikel('Parmaschinken', 'bild:schinken', _f, ['serrano', 'serranoschinken', 'prosciutto', 'iberico', 'coppa', 'bresaola', 'bündnerfleisch', 'pancetta', 'pastrami']),
    Grundartikel('Speck', 'bild:speck', _f, ['speckwürfel', 'schinkenwürfel', 'schinkenspeck', 'räucherspeck', 'katenspeck', 'südtiroler speck', 'geräuchertes']),
    Grundartikel('Bacon', 'bild:speck', _f, ['frühstücksspeck', 'baconscheiben']),
    // ── Fisch ─────────────────────────────────────────────────────────────────
    Grundartikel('Fisch', 'bild:fisch', _f, ['fischfilet', 'frischer fisch', 'tilapia', 'pangasius', 'seehecht']),
    Grundartikel('Lachs', 'bild:lachs', _f, ['lachsfilet', 'lachssteak', 'wildlachs']),
    Grundartikel('Räucherlachs', 'bild:lachs', _f, ['graved lachs', 'stremellachs', 'geräucherter lachs', 'lachsscheiben']),
    Grundartikel('Seelachs', 'bild:fischfilet', _f, ['alaska-seelachs', 'seelachsfilet', 'schellfisch']),
    Grundartikel('Kabeljau', 'bild:fischfilet', _f, ['kabeljaufilet', 'dorsch', 'skrei']),
    Grundartikel('Rotbarsch', 'bild:fischfilet', _f, ['rotbarschfilet', 'zander', 'zanderfilet', 'viktoriabarsch', 'welsfilet']),
    Grundartikel('Forelle', 'bild:fisch', _f, ['forellenfilet', 'räucherforelle', 'saibling']),
    Grundartikel('Scholle', 'bild:fischfilet', _f, ['schollenfilet', 'seezunge', 'heilbutt']),
    Grundartikel('Dorade', 'bild:fisch', _f, ['doraden', 'wolfsbarsch']),
    Grundartikel('Karpfen', 'bild:fisch', _f),
    Grundartikel('Makrele', 'bild:fisch', _f, ['makrelen', 'räuchermakrele', 'makrelenfilet', 'bückling', 'räucherfisch', 'schillerlocken', 'räucheraal']),
    Grundartikel('Hering', 'bild:fisch', _f, ['heringe', 'bismarckhering', 'bratheringe', 'brathering', 'heringsfilet']),
    Grundartikel('Matjes', 'bild:fischfilet', _f, ['matjesfilet', 'matjesfilets', 'rollmops', 'rollmöpse']),
    Grundartikel('Garnelen', 'bild:garnelen', _f, ['garnele', 'shrimps', 'krabben', 'scampi', 'riesengarnelen', 'nordseekrabben', 'prawns']),
    Grundartikel('Meeresfrüchte', 'bild:meeresfruechte', _f, ['frutti di mare']),
    Grundartikel('Tintenfisch', 'bild:meeresfruechte', _f, ['calamari', 'calamares', 'tintenfischringe', 'oktopus', 'pulpo']),
    Grundartikel('Muscheln', 'bild:meeresfruechte', _f, ['miesmuscheln', 'jakobsmuscheln', 'austern']),
    Grundartikel('Surimi', 'bild:meeresfruechte', _f, ['krebsfleisch', 'flusskrebse', 'hummer']),
    Grundartikel('Kaviar', 'bild:fischdose', _f, ['fischrogen']),
    Grundartikel('Sushi', 'bild:gruppe-fleisch-fisch-veggie', _f),
    Grundartikel('Thunfisch', 'bild:fischdose', _v, ['thunfischdose', 'thunfisch dose']),
    Grundartikel('Fischkonserven', 'bild:fischdose', _v, ['sardinen', 'ölsardinen', 'heringsdose', 'hering in tomatensauce', 'makrele dose']),
    Grundartikel('Sardellen', 'bild:fischdose', _v, ['anchovis', 'sardellenfilets', 'sardellenpaste']),
    // ── Veggie ────────────────────────────────────────────────────────────────
    Grundartikel('Tofu', 'bild:veggie', _f, ['naturtofu', 'seidentofu']),
    Grundartikel('Räuchertofu', 'bild:veggie', _f),
    Grundartikel('Veggie-Hack', 'bild:veggie', _f, ['veganes hack', 'vegetarisches hack', 'sojahack', 'sojagranulat', 'sojaschnetzel']),
    Grundartikel('Veganer Aufschnitt', 'bild:veggie', _f, ['vegane wurst', 'vegetarische wurst', 'vegane salami', 'veggie wurst']),
    Grundartikel('Vegane Würstchen', 'bild:veggie', _f, ['vegane bratwurst', 'veggie bratwurst', 'vegetarische würstchen']),
    Grundartikel('Veggie-Burger', 'bild:veggie', _f, ['veggie burger', 'vegane burger', 'gemüsebratlinge', 'bratlinge', 'gemüsefrikadellen']),
    Grundartikel('Veganes Schnitzel', 'bild:veggie', _f, ['vegane nuggets', 'veggie schnitzel', 'vegetarisches schnitzel', 'vegane schnitzel']),
    Grundartikel('Fleischersatz', 'bild:veggie', _f, ['seitan', 'tempeh', 'veganes gyros', 'veganes geschnetzeltes']),
    Grundartikel('Falafel', 'bild:falafel', _f),
    // ── Feinkost gekühlt ──────────────────────────────────────────────────────
    Grundartikel('Fleischsalat', 'bild:feinkostsalat', _f, ['wurstsalat', 'geflügelsalat']),
    Grundartikel('Kartoffelsalat', 'bild:feinkostsalat', _f),
    Grundartikel('Nudelsalat', 'bild:feinkostsalat', _f),
    Grundartikel('Krautsalat', 'bild:feinkostsalat', _f, ['coleslaw', 'farmersalat']),
    Grundartikel('Eiersalat', 'bild:feinkostsalat', _f),
    Grundartikel('Heringssalat', 'bild:feinkostsalat', _f, ['matjessalat', 'krabbensalat', 'thunfischsalat']),
    Grundartikel('Feinkostsalat', 'bild:feinkostsalat', _f, ['feinkost', 'budapester salat', 'fertigsalat', 'salatschale']),
    Grundartikel('Antipasti', 'bild:oliven', _f, ['gefüllte peperoni', 'eingelegte antipasti', 'getrocknete tomaten in öl']),
    Grundartikel('Dips', 'bild:feinkostsalat', _f, ['dip', 'kräuterdip', 'knoblauchdip']),
    Grundartikel('Hummus', 'bild:feinkostsalat', _f),
    // ── Tiefkühl ──────────────────────────────────────────────────────────────
    Grundartikel('Pizza', 'bild:pizza', _t, ['tiefkühlpizza', 'tk-pizza', 'tk pizza', 'salamipizza', 'pizza margherita', 'minipizza']),
    Grundartikel('Flammkuchen', 'bild:pizza', _t, ['flammkuchen tk']),
    Grundartikel('Pizzasnacks', 'bild:pizza', _t, ['pizzabrötchen', 'piccolinis', 'pizzataschen', 'calzone']),
    Grundartikel('Pommes', 'bild:pommes', _t, ['pommes frites', 'fritten', 'backofenpommes', 'süßkartoffelpommes']),
    Grundartikel('Kroketten', 'bild:kartoffelecken', _t, ['krokette', 'herzoginkartoffeln']),
    Grundartikel('Rösti', 'bild:kartoffelecken', _t, ['röstiecken', 'rösti ecken', 'hash browns']),
    Grundartikel('Kartoffelecken', 'bild:kartoffelecken', _t, ['wedges', 'potato wedges', 'kartoffelspalten', 'country potatoes']),
    Grundartikel('Kartoffelpuffer', 'bild:kartoffelecken', _t, ['reibekuchen', 'reiberdatschi', 'reibekuchenteig', 'kartoffelpuffer tk']),
    Grundartikel('Bratkartoffeln', 'bild:kartoffelecken', _t),
    Grundartikel('Kartoffelgratin', 'bild:auflauf', _t, ['gratin', 'kartoffelauflauf']),
    Grundartikel('Fischstäbchen', 'bild:fischstaebchen', _t, ['backfisch', 'backfischstäbchen']),
    Grundartikel('Schlemmerfilet', 'bild:fischfilet', _t, ['fischgratin', 'bordelaise']),
    Grundartikel('Fischfrikadellen', 'bild:frikadellen', _t, ['fischburger', 'fischfrikadelle']),
    Grundartikel('Tiefkühlgemüse', 'bild:tk-gemuese', _t, ['tk-gemüse', 'tk gemüse', 'erbsen tk', 'buttergemüse', 'gemüsepfanne', 'pfannengemüse', 'kaisergemüse', 'tk-erbsen', 'tk-brokkoli']),
    Grundartikel('Rahmspinat', 'bild:spinat', _t, ['tk-spinat', 'spinat tk', 'blubb']),
    Grundartikel('Beeren TK', 'bild:beeren', _t, ['tk-beeren', 'tiefkühlbeeren', 'tk obst', 'gefrorene beeren', 'tk-himbeeren']),
    Grundartikel('Kräuter TK', 'bild:kraeutertopf', _t, ['tk-kräuter', '8 kräuter']),
    Grundartikel('Eis', 'bild:eis', _t, ['speiseeis', 'eiscreme', 'vanilleeis', 'schokoeis', 'eisbecher', 'sorbet']),
    Grundartikel('Eis am Stiel', 'bild:eis-am-stiel', _t, ['magnum', 'stieleis', 'wassereis', 'eis in der waffel', 'cornetto']),
    Grundartikel('Eiswürfel', 'bild:eiswuerfel', _t, ['crushed ice']),
    Grundartikel('Fertiggericht', 'bild:auflauf', _t, ['tiefkühlgericht', 'mikrowellengericht', 'nasi goreng', 'bami goreng', 'paella', 'asiapfanne', 'fertigessen']),
    Grundartikel('Lasagne', 'bild:auflauf', _t, ['cannelloni']),
    Grundartikel('Frühlingsrollen', 'bild:gefuellte-teigtaschen', _t, ['frühlingsrolle', 'minifrühlingsrollen']),
    Grundartikel('Teigtaschen', 'bild:gefuellte-teigtaschen', _t, ['piroggen', 'empanadas']),
    Grundartikel('Tiefkühlkuchen', 'bild:kuchen', _t, ['tiefkühltorte', 'tk-kuchen', 'windbeutel', 'eclairs']),
    Grundartikel('Apfelstrudel', 'bild:kaiserschmarrn', _t, ['strudel']),
    Grundartikel('Dampfnudeln', 'bild:kloesse', _t, ['germknödel', 'buchteln', 'zwetschgenknödel', 'marillenknödel', 'rohrnudeln']),
    Grundartikel('Kaiserschmarrn', 'bild:kaiserschmarrn', _t),
    Grundartikel('Baguettes TK', 'bild:baguette', _t, ['ofenbaguette', 'pizzabaguette', 'tk-baguette']),
    Grundartikel('Tiefkühlbrötchen', 'bild:broetchen', _t, ['tk-brötchen', 'tk brötchen']),
    // ── Klöße & frische Teigwaren ─────────────────────────────────────────────
    Grundartikel('Klöße', 'bild:kloesse', _v, ['kloß', 'knödel', 'kartoffelklöße', 'kartoffelknödel', 'rohe klöße', 'kloßpulver', 'knödel im kochbeutel', 'kochbeutelklöße', 'thüringer klöße', 'miniknödel', 'böhmische knödel']),
    Grundartikel('Kloßteig', 'bild:kloesse', _v, ['knödelteig', 'kloßmasse', 'kartoffelteig']),
    Grundartikel('Semmelknödel', 'bild:kloesse', _v, ['brezenknödel', 'serviettenknödel', 'speckknödel', 'spinatknödel']),
    Grundartikel('Kartoffelpüree', 'bild:fix-produkte', _v, ['püree', 'kartoffelpüreepulver', 'kartoffelbrei', 'stampfkartoffeln', 'kartoffelstock']),
    Grundartikel('Gnocchi', 'bild:gnocchi', _v),
    Grundartikel('Schupfnudeln', 'bild:schupfnudeln', _v, ['fingernudeln']),
    Grundartikel('Spätzle', 'bild:spaetzle', _v, ['knöpfle', 'eierspätzle', 'käsespätzle']),
    Grundartikel('Maultaschen', 'bild:maultaschen', _v, ['maultasche']),
    Grundartikel('Tortellini', 'bild:tortellini', _v, ['tortelloni', 'frische pasta', 'cappelletti']),
    Grundartikel('Ravioli', 'bild:ravioli', _v, ['ravioli dose']),
    // ── Nudeln, Reis, Getreide ────────────────────────────────────────────────
    Grundartikel('Nudeln', 'bild:nudeln', _v, ['pasta', 'eiernudeln', 'teigwaren', 'vollkornnudeln', 'bandnudeln', 'rigatoni', 'linguine', 'schmetterlingsnudeln', 'spiralnudeln', 'dinkelnudeln']),
    Grundartikel('Spaghetti', 'bild:spaghetti', _v, ['spagetti', 'spaghettini', 'capellini']),
    Grundartikel('Penne', 'bild:penne', _v),
    Grundartikel('Fusilli', 'bild:fusilli', _v),
    Grundartikel('Makkaroni', 'bild:makkaroni', _v, ['maccheroni', 'hörnchennudeln', 'röhrennudeln']),
    Grundartikel('Farfalle', 'bild:farfalle', _v),
    Grundartikel('Tagliatelle', 'bild:tagliatelle', _v, ['pappardelle']),
    Grundartikel('Lasagneplatten', 'bild:lasagneplatten', _v, ['lasagneblätter', 'lasagnenudeln']),
    Grundartikel('Suppennudeln', 'bild:suppennudeln', _v, ['buchstabennudeln', 'fadennudeln', 'sternchennudeln']),
    Grundartikel('Kritharaki', 'bild:kritharaki', _v, ['orzo', 'reisförmige nudeln']),
    Grundartikel('Mie-Nudeln', 'bild:mie-nudeln', _v, ['asianudeln', 'wok-nudeln', 'woknudeln', 'mienudeln']),
    Grundartikel('Linsennudeln', 'bild:linsennudeln', _v, ['kichererbsennudeln', 'glutenfreie nudeln', 'proteinnudeln']),
    Grundartikel('Reis', 'bild:reis', _v, ['langkornreis', 'kochbeutelreis', 'naturreis', 'parboiled reis', 'wildreis', 'expressreis', 'rundkornreis']),
    Grundartikel('Basmatireis', 'bild:reis', _v, ['basmati']),
    Grundartikel('Jasminreis', 'bild:reis', _v, ['duftreis']),
    Grundartikel('Risottoreis', 'bild:reis', _v, ['risotto', 'arborio']),
    Grundartikel('Milchreis (trocken)', 'bild:reis', _v, ['milchreiskörner']),
    Grundartikel('Couscous', 'bild:getreide', _v, ['cous cous']),
    Grundartikel('Bulgur', 'bild:getreide', _v),
    Grundartikel('Quinoa', 'bild:getreide', _v),
    Grundartikel('Hirse', 'bild:getreide', _v, ['speisehirse', 'buchweizenflocken']),
    Grundartikel('Polenta', 'bild:getreide', _v, ['maisgrieß', 'sterz']),
    Grundartikel('Grieß', 'bild:getreide', _v, ['weichweizengrieß', 'hartweizengrieß', 'dinkelgrieß']),
    Grundartikel('Graupen', 'bild:getreide', _v, ['perlgraupen', 'rollgerstl']),
    Grundartikel('Haferflocken', 'bild:haferflocken', _v, ['hafer', 'zarte haferflocken', 'kernige haferflocken', 'schmelzflocken', 'dinkelflocken']),
    Grundartikel('Porridge', 'bild:haferflocken', _v, ['oatmeal', 'haferbrei']),
    Grundartikel('Haferkleie', 'bild:haferflocken', _v, ['weizenkleie', 'dinkelkleie', 'kleie']),
    Grundartikel('Müsli', 'bild:muesli', _v, ['früchtemüsli', 'schokomüsli']),
    Grundartikel('Knuspermüsli', 'bild:muesli', _v, ['granola', 'crunchy müsli', 'crunchy']),
    Grundartikel('Cornflakes', 'bild:muesli', _v, ['frühstücksflocken', 'cerealien', 'cereals', 'flakes', 'smacks', 'cini minis', 'choco pops']),
    // ── Konserven, Hülsenfrüchte ──────────────────────────────────────────────
    Grundartikel('Linsen', 'bild:linsen', _v, ['tellerlinsen', 'belugalinsen', 'berglinsen']),
    Grundartikel('Rote Linsen', 'bild:linsen', _v),
    Grundartikel('Kichererbsen', 'bild:linsen', _v, ['kichererbsen dose']),
    Grundartikel('Kidneybohnen', 'bild:huelsenfruechte', _v, ['kidneybohnen dose']),
    Grundartikel('Weiße Bohnen', 'bild:huelsenfruechte', _v, ['weiße riesenbohnen', 'trockenbohnen', 'schwarze bohnen']),
    Grundartikel('Baked Beans', 'bild:konserve', _v, ['bohnen in tomatensauce', 'chili-bohnen']),
    Grundartikel('Mais (Dose)', 'bild:dose-mais', _v, ['dosenmais', 'gemüsemais']),
    Grundartikel('Erbsen (Dose)', 'bild:konserve', _v, ['erbsen und möhren', 'leipziger allerlei']),
    Grundartikel('Dosentomaten', 'bild:dosentomaten', _v, ['gehackte tomaten', 'pizzatomaten', 'geschälte tomaten', 'stückige tomaten', 'tomatenstücke']),
    Grundartikel('Passierte Tomaten', 'bild:passierte-tomaten', _v, ['passata', 'tomatenpassata']),
    Grundartikel('Tomatenmark', 'bild:tomatenmark', _v),
    Grundartikel('Getrocknete Tomaten', 'bild:eingelegtes', _v, ['trockentomaten']),
    Grundartikel('Konserven', 'bild:konserve', _v, ['dosen', 'gemüsekonserven', 'champignons dose', 'pilze dose']),
    Grundartikel('Obstkonserven', 'bild:obst-im-glas', _v, ['dosenobst', 'ananas dose', 'pfirsiche dose', 'fruchtcocktail']),
    Grundartikel('Schattenmorellen', 'bild:obst-im-glas', _v, ['sauerkirschen glas', 'kirschen glas']),
    Grundartikel('Apfelmus', 'bild:apfelmus', _v, ['apfelmark', 'apfelkompott', 'kompott']),
    Grundartikel('Sauerkraut', 'bild:eingelegtes', _v, ['weinsauerkraut', 'mildessa']),
    Grundartikel('Rotkohl (Glas)', 'bild:eingelegtes', _v, ['apfelrotkohl glas']),
    Grundartikel('Gewürzgurken', 'bild:eingelegtes', _v, ['essiggurken', 'cornichons', 'saure gurken', 'senfgurken', 'spreewälder gurken', 'gurkenglas', 'dänischer gurkensalat', 'burgergurken']),
    Grundartikel('Oliven', 'bild:oliven', _v, ['grüne oliven', 'schwarze oliven']),
    Grundartikel('Kapern', 'bild:eingelegtes', _v),
    Grundartikel('Peperoni (Glas)', 'bild:eingelegtes', _v, ['peperoni', 'eingelegte peperoni', 'pfefferonen']),
    Grundartikel('Silberzwiebeln', 'bild:eingelegtes', _v, ['mixed pickles', 'perlzwiebeln', 'eingelegtes gemüse']),
    Grundartikel('Eintopf', 'bild:suppe', _v, ['linseneintopf', 'erbseneintopf', 'linsensuppe', 'gulaschsuppe', 'chili con carne', 'erbsensuppe']),
    Grundartikel('Suppe', 'bild:suppe', _v, ['tütensuppe', 'nudelsuppe', 'fertigsuppe', 'tomatensuppe', 'kartoffelsuppe', 'hühnersuppe', 'zwiebelsuppe', 'spargelsuppe']),
    Grundartikel('Instantnudeln', 'bild:mie-nudeln', _v, ['ramen', 'instantsuppe', 'yum yum', 'instant nudeln', '5-minuten-terrine', 'fertignudeln']),
    Grundartikel('Kokosmilch', 'bild:konserve', _v, ['kokoscreme']),
    // ── Saucen, Öl, Aufstrich ─────────────────────────────────────────────────
    Grundartikel('Öl', 'bild:oel', _v, ['speiseöl', 'bratöl', 'pflanzenöl', 'frittieröl', 'frittierfett']),
    Grundartikel('Olivenöl', 'bild:olivenoel', _v),
    Grundartikel('Sonnenblumenöl', 'bild:oel', _v),
    Grundartikel('Rapsöl', 'bild:oel', _v),
    Grundartikel('Kokosöl', 'bild:gruppe-vorrat', _v),
    Grundartikel('Sesamöl', 'bild:oel', _v, ['walnussöl', 'leinöl', 'kürbiskernöl', 'trüffelöl', 'erdnussöl', 'traubenkernöl']),
    Grundartikel('Essig', 'bild:essig', _v, ['weinessig', 'weißweinessig', 'kräuteressig', 'branntweinessig', 'rotweinessig', 'tafelessig', 'reisessig']),
    Grundartikel('Balsamico', 'bild:essig', _v, ['balsamicoessig', 'balsamicocreme', 'crema di balsamico']),
    Grundartikel('Apfelessig', 'bild:essig', _v),
    Grundartikel('Essigessenz', 'bild:essig', _v),
    Grundartikel('Senf', 'bild:senf', _v, ['mittelscharfer senf', 'dijonsenf', 'süßer senf', 'scharfer senf']),
    Grundartikel('Ketchup', 'bild:ketchup', _v, ['tomatenketchup', 'curryketchup']),
    Grundartikel('Mayonnaise', 'bild:mayonnaise', _v, ['mayo', 'salatmayonnaise', 'miracel whip', 'salatcreme']),
    Grundartikel('Remoulade', 'bild:mayonnaise', _v, ['aioli', 'cocktailsauce', 'burgersauce']),
    Grundartikel('Currysauce', 'bild:grillsauce', _v, ['currysoße']),
    Grundartikel('Grillsauce', 'bild:grillsauce', _v, ['bbq sauce', 'barbecuesauce', 'bbq-sauce', 'knoblauchsauce', 'grillsoßen', 'schaschliksauce', 'zigeunersauce', 'steaksauce']),
    Grundartikel('Sojasauce', 'bild:wuerzsauce', _v, ['sojasoße', 'teriyaki', 'teriyakisauce']),
    Grundartikel('Chilisauce', 'bild:grillsauce', _v, ['sriracha', 'tabasco', 'sweet chili sauce', 'süß-saure sauce', 'scharfe sauce']),
    Grundartikel('Salsa', 'bild:passierte-tomaten', _v, ['salsasauce', 'tacosauce', 'guacamole', 'käsedip']),
    Grundartikel('Worcestersauce', 'bild:wuerzsauce', _v, ['worcester sauce']),
    Grundartikel('Salatdressing', 'bild:grillsauce', _v, ['dressing', 'salatsauce', 'salatkräuter', 'salatfix', 'joghurtdressing', 'vinaigrette']),
    Grundartikel('Pesto', 'bild:pesto', _v, ['pesto rosso', 'pesto genovese', 'grünes pesto', 'rotes pesto']),
    Grundartikel('Nudelsauce', 'bild:passierte-tomaten', _v, ['pastasauce', 'bolognese', 'arrabbiata', 'tomatensauce', 'carbonara', 'spaghettisauce', 'tomatensoße', 'lasagnesauce']),
    Grundartikel('Bratensauce', 'bild:fix-produkte', _v, ['bratensoße', 'soße', 'sauce', 'jägersauce', 'rahmsauce', 'pfeffersauce', 'bratensaft', 'soßenpulver']),
    Grundartikel('Sauce Hollandaise', 'bild:fix-produkte', _v, ['hollandaise', 'sauce béarnaise']),
    Grundartikel('Fix-Produkte', 'bild:fix-produkte', _v, ['fixprodukte', 'maggi fix', 'knorr fix', 'würzmischung', 'fix für']),
    Grundartikel('Marmelade', 'bild:marmelade', _v, ['konfitüre', 'gelee', 'fruchtaufstrich', 'erdbeermarmelade']),
    Grundartikel('Pflaumenmus', 'bild:marmelade', _v, ['powidl', 'zwetschgenmus']),
    Grundartikel('Honig', 'bild:honig', _v, ['blütenhonig', 'waldhonig']),
    Grundartikel('Sirup', 'bild:sirup', _v, ['ahornsirup', 'agavendicksaft', 'zuckerrübensirup', 'rübenkraut', 'dattelsirup']),
    Grundartikel('Nutella', 'bild:nusscreme', _v, ['nussnougatcreme', 'schokocreme', 'nougatcreme', 'nuss-nougat-creme', 'schokoaufstrich']),
    Grundartikel('Erdnussbutter', 'bild:nusscreme', _v, ['erdnusscreme', 'peanutbutter', 'erdnussmus']),
    Grundartikel('Nussmus', 'bild:nusscreme', _v, ['mandelmus', 'cashewmus', 'tahini', 'tahin', 'sesammus', 'pistaziencreme']),
    Grundartikel('Brotaufstrich', 'bild:gruppe-vorrat', _v, ['aufstrich', 'veganer aufstrich', 'gemüseaufstrich', 'bruschetta-aufstrich']),
    Grundartikel('Nüsse', 'bild:nuesse', _v, ['nussmischung', 'nussmix', 'pekannüsse', 'paranüsse', 'macadamia', 'haselnusskerne']),
    Grundartikel('Walnüsse', 'bild:walnuss', _v, ['walnusskerne', 'walnuss']),
    Grundartikel('Haselnüsse', 'bild:nuesse', _v, ['haselnuss']),
    Grundartikel('Mandeln', 'bild:mandeln', _v, ['mandelkerne', 'mandel']),
    Grundartikel('Cashewkerne', 'bild:nussmischung', _v, ['cashews', 'cashewnüsse', 'cashew']),
    Grundartikel('Pistazien', 'bild:nussmischung', _v, ['pistazie']),
    Grundartikel('Pinienkerne', 'bild:kerne', _v),
    Grundartikel('Kürbiskerne', 'bild:kerne', _v),
    Grundartikel('Sonnenblumenkerne', 'bild:kerne', _v),
    Grundartikel('Leinsamen', 'bild:kerne', _v, ['chiasamen', 'flohsamenschalen', 'flohsamen', 'hanfsamen']),
    Grundartikel('Sesam', 'bild:kerne', _v),
    Grundartikel('Rosinen', 'bild:trockenfruechte', _v, ['sultaninen', 'weinbeeren', 'korinthen', 'weinberl']),
    Grundartikel('Trockenfrüchte', 'bild:trockenfruechte', _v, ['trockenobst', 'getrocknete aprikosen', 'trockenpflaumen', 'getrocknete feigen', 'bananenchips', 'apfelringe', 'getrocknete cranberries']),
    // ── Gewürze & Backen ──────────────────────────────────────────────────────
    Grundartikel('Mehl', 'bild:mehl', _w, ['weizenmehl', 'type 405', 'vollkornmehl', 'brotbackmischung', 'pizzamehl', 'roggenmehl', 'mandelmehl']),
    Grundartikel('Dinkelmehl', 'bild:mehl', _w),
    Grundartikel('Speisestärke', 'bild:mehl', _w, ['stärke', 'maisstärke', 'mondamin', 'kartoffelstärke']),
    Grundartikel('Soßenbinder', 'bild:fix-produkte', _w, ['mehlschwitze']),
    Grundartikel('Zucker', 'bild:zucker', _w, ['haushaltszucker', 'würfelzucker', 'kandis', 'zuckerwürfel']),
    Grundartikel('Brauner Zucker', 'bild:zucker', _w, ['rohrzucker', 'rohrohrzucker']),
    Grundartikel('Puderzucker', 'bild:zucker', _w, ['staubzucker']),
    Grundartikel('Vanillezucker', 'bild:backpulver', _w, ['vanillinzucker', 'vanilleschoten', 'vanilleextrakt', 'vanille', 'vanillearoma', 'backaroma']),
    Grundartikel('Gelierzucker', 'bild:zucker', _w),
    Grundartikel('Süßstoff', 'bild:zucker', _w, ['stevia', 'xylit', 'erythrit', 'birkenzucker', 'süßungsmittel', 'traubenzucker']),
    Grundartikel('Backpulver', 'bild:backpulver', _w, ['natron', 'speisenatron', 'kaisernatron']),
    Grundartikel('Hefe', 'bild:hefe', _w, ['trockenhefe', 'frischhefe', 'backhefe', 'germ']),
    Grundartikel('Gelatine', 'bild:backpulver', _w, ['agar-agar', 'agartine', 'blattgelatine', 'sofortgelatine']),
    Grundartikel('Sahnesteif', 'bild:backpulver', _w, ['sahnefestiger']),
    Grundartikel('Tortenguss', 'bild:backpulver', _w),
    Grundartikel('Puddingpulver', 'bild:backpulver', _w),
    Grundartikel('Backmischung', 'bild:backpulver', _w, ['kuchenbackmischung', 'backmischungen', 'pfannkuchenmischung']),
    Grundartikel('Pfannkuchen', 'bild:kaiserschmarrn', _w, ['pancakes', 'eierkuchen', 'crêpes', 'palatschinken']),
    Grundartikel('Kuvertüre', 'bild:schokolade', _w, ['backschokolade', 'blockschokolade', 'schokotropfen', 'schokoraspel', 'kuchenglasur', 'schokoglasur']),
    Grundartikel('Schokostreusel', 'bild:gruppe-gewuerze-backen', _w, ['streusel', 'zuckerstreusel', 'zuckerschrift', 'tortendeko', 'kuchendeko', 'dekorstreusel']),
    Grundartikel('Backkakao', 'bild:kakao', _w, ['back-kakao']),
    Grundartikel('Marzipan', 'bild:gruppe-gewuerze-backen', _w, ['marzipanrohmasse', 'nougat']),
    Grundartikel('Gemahlene Mandeln', 'bild:mandeln', _w, ['mandelblättchen', 'gehackte mandeln', 'gemahlene haselnüsse', 'gehackte haselnüsse', 'mandelstifte']),
    Grundartikel('Kokosraspel', 'bild:gruppe-gewuerze-backen', _w, ['kokosflocken']),
    Grundartikel('Mohn', 'bild:kerne', _w, ['mohnback', 'blaumohn']),
    Grundartikel('Zitronat', 'bild:gruppe-gewuerze-backen', _w, ['orangeat', 'zitronenschale', 'orangenschale', 'belegkirschen']),
    Grundartikel('Zitronensaft', 'bild:zitronensaft', _w, ['zitronensaftkonzentrat', 'limettensaft']),
    Grundartikel('Backoblaten', 'bild:gruppe-gewuerze-backen', _w, ['oblaten']),
    Grundartikel('Salz', 'bild:salz', _w, ['meersalz', 'jodsalz', 'speisesalz', 'kräutersalz']),
    Grundartikel('Pfeffer', 'bild:pfeffer', _w, ['pfefferkörner', 'schwarzer pfeffer', 'weißer pfeffer', 'bunter pfeffer']),
    Grundartikel('Paprikapulver', 'bild:gewuerz-rot', _w, ['paprika edelsüß', 'rosenpaprika', 'geräuchertes paprikapulver']),
    Grundartikel('Currypulver', 'bild:gewuerz', _w, ['curry']),
    Grundartikel('Zimt', 'bild:zimt', _w, ['zimtstangen', 'zimtpulver']),
    Grundartikel('Kurkuma', 'bild:gewuerz', _w, ['curcuma']),
    Grundartikel('Kreuzkümmel', 'bild:gewuerz', _w, ['cumin']),
    Grundartikel('Kümmel', 'bild:gewuerz', _w),
    Grundartikel('Muskat', 'bild:gewuerz', _w, ['muskatnuss', 'muskatnüsse']),
    Grundartikel('Oregano', 'bild:gewuerz-gruen', _w),
    Grundartikel('Thymian', 'bild:gewuerz-gruen', _w),
    Grundartikel('Rosmarin', 'bild:gewuerz-gruen', _w),
    Grundartikel('Majoran', 'bild:gewuerz-gruen', _w, ['bohnenkraut']),
    Grundartikel('Lorbeerblätter', 'bild:gewuerz-gruen', _w, ['lorbeer', 'lorbeerblatt']),
    Grundartikel('Nelken', 'bild:gewuerz', _w, ['gewürznelken', 'piment', 'wacholderbeeren', 'sternanis', 'kardamom', 'anis']),
    Grundartikel('Chiliflocken', 'bild:gewuerz-rot', _w, ['chilipulver', 'cayennepfeffer']),
    Grundartikel('Knoblauchpulver', 'bild:gewuerz', _w, ['knoblauchgranulat', 'zwiebelpulver']),
    Grundartikel('Gewürze', 'bild:gewuerz', _w, ['gewürzmischung', 'safran', 'fenchelsamen', 'senfkörner']),
    Grundartikel('Italienische Kräuter', 'bild:gewuerz-gruen', _w, ['kräuter der provence', 'getrocknete kräuter']),
    Grundartikel('Grillgewürz', 'bild:gewuerz-rot', _w, ['steakgewürz', 'hähnchengewürz', 'brathähnchengewürz', 'gyrosgewürz', 'pommesgewürz', 'pommessalz', 'hackfleischgewürz']),
    Grundartikel('Marinade', 'bild:grillsauce', _w, ['grillmarinade', 'fleischmarinade']),
    Grundartikel('Brühe', 'bild:bruehe', _w, ['bouillon', 'brühwürfel', 'fleischbrühe', 'klare brühe']),
    Grundartikel('Gemüsebrühe', 'bild:bruehe', _w, ['gemüsebrühe pulver', 'gemüsebouillon']),
    Grundartikel('Hühnerbrühe', 'bild:bruehe', _w, ['rinderbrühe', 'hühnerbouillon']),
    Grundartikel('Fond', 'bild:bruehe', _w, ['gemüsefond', 'rinderfond', 'kalbsfond', 'geflügelfond', 'bratenfond']),
    Grundartikel('Maggi', 'bild:wuerzsauce', _w, ['maggi würze', 'flüssigwürze', 'würze']),
    Grundartikel('Röstzwiebeln', 'bild:gruppe-gewuerze-backen', _w),
    // ── Süßes & Snacks ────────────────────────────────────────────────────────
    Grundartikel('Schokolade', 'bild:schokolade', _s, ['tafelschokolade', 'vollmilchschokolade', 'milka', 'ritter sport', 'schoko', 'weiße schokolade', 'lindt']),
    Grundartikel('Zartbitterschokolade', 'bild:schokolade', _s, ['zartbitter', 'dunkle schokolade', 'bitterschokolade']),
    Grundartikel('Schokoriegel', 'bild:riegel', _s, ['snickers', 'mars', 'twix', 'kinderriegel', 'kinder riegel', 'duplo', 'hanuta', 'knoppers', 'kitkat', 'bounty']),
    Grundartikel('Überraschungseier', 'bild:schokofiguren', _s, ['überraschungsei', 'ü-ei', 'ü-eier', 'schokobons', 'kinderschokolade']),
    Grundartikel('Schokolinsen', 'bild:pralinen', _s, ['smarties', 'm&ms']),
    Grundartikel('Schokoküsse', 'bild:pralinen', _s, ['schokokuss', 'schaumküsse', 'dickmanns']),
    Grundartikel('Schokohase', 'bild:schokofiguren', _s, ['osterhase', 'schokoladeneier', 'schokoeier', 'osterschokolade']),
    Grundartikel('Schokonikolaus', 'bild:schokofiguren', _s, ['nikolaus', 'weihnachtsmann', 'adventskalender', 'weihnachtsschokolade']),
    Grundartikel('Kekse', 'bild:kekse', _s, ['keks', 'cookies', 'gebäck', 'doppelkekse', 'prinzenrolle', 'oreo', 'mürbegebäck']),
    Grundartikel('Butterkekse', 'bild:kekse', _s, ['butterkeks', 'leibniz']),
    Grundartikel('Waffeln', 'bild:waffeln', _s, ['neapolitaner', 'waffelröllchen', 'eiswaffeln', 'manner']),
    Grundartikel('Belgische Waffeln', 'bild:waffeln', _s, ['frische waffeln', 'lütticher waffeln']),
    Grundartikel('Gummibärchen', 'bild:gummibaerchen', _s, ['haribo', 'fruchtgummi', 'weingummi', 'saure schlangen', 'goldbären', 'gummitiere']),
    Grundartikel('Lakritz', 'bild:gruppe-suesses-snacks', _s, ['lakritze', 'lakritzschnecken']),
    Grundartikel('Bonbons', 'bild:bonbons', _s, ['bonbon', 'zuckerl', 'hustenbonbons', 'pfefferminz', 'pfefferminzbonbons', 'karamellbonbons', 'toffee', 'tic tac']),
    Grundartikel('Lutscher', 'bild:lutscher', _s, ['lolli', 'lollis', 'zuckerwatte']),
    Grundartikel('Kaugummi', 'bild:gruppe-suesses-snacks', _s, ['kaugummis']),
    Grundartikel('Marshmallows', 'bild:gruppe-suesses-snacks', _s, ['mäusespeck', 'schaumzucker']),
    Grundartikel('Süßigkeiten', 'bild:gruppe-suesses-snacks', _s, ['süßes', 'naschzeug', 'süßkram']),
    Grundartikel('Chips', 'bild:chips', _s, ['kartoffelchips', 'pringles', 'paprikachips', 'linsenchips', 'kesselchips']),
    Grundartikel('Tortillachips', 'bild:chips', _s, ['nachos', 'tortilla-chips', 'doritos']),
    Grundartikel('Erdnussflips', 'bild:chips', _s, ['flips']),
    Grundartikel('Erdnüsse', 'bild:erdnuesse', _s, ['geröstete erdnüsse', 'gesalzene erdnüsse', 'erdnuss', 'wasabi-nüsse', 'gebrannte mandeln']),
    Grundartikel('Studentenfutter', 'bild:nussmischung', _s, ['trail mix', 'nuss-frucht-mix']),
    Grundartikel('Salzstangen', 'bild:salzstangen', _s, ['salzbrezeln', 'salzgebäck', 'grissini']),
    Grundartikel('Cracker', 'bild:salzstangen', _s, ['tuc', 'käsecracker', 'partycracker', 'brotchips']),
    Grundartikel('Knabberzeug', 'bild:chips', _s, ['snacks', 'knabbereien', 'knabbermischung', 'knabbergebäck', 'snack']),
    Grundartikel('Popcorn', 'bild:popcorn', _s, ['mikrowellenpopcorn', 'popcornmais']),
    Grundartikel('Müsliriegel', 'bild:riegel', _s, ['riegel', 'energieriegel', 'nussriegel', 'corny', 'fruchtriegel']),
    Grundartikel('Proteinriegel', 'bild:riegel', _s, ['eiweißriegel']),
    Grundartikel('Pralinen', 'bild:pralinen', _s, ['merci', 'ferrero', 'mon chéri', 'raffaello', 'rocher', 'toffifee', 'celebrations']),
    Grundartikel('Lebkuchen', 'bild:lebkuchen', _s, ['elisenlebkuchen', 'pfefferkuchen', 'printen']),
    Grundartikel('Spekulatius', 'bild:kekse', _s, ['zimtsterne', 'vanillekipferl', 'dominosteine', 'weihnachtsgebäck', 'plätzchen']),
    Grundartikel('Stollen', 'bild:lebkuchen', _s, ['christstollen', 'marzipanstollen', 'panettone']),
    // ── Getränke ──────────────────────────────────────────────────────────────
    Grundartikel('Wasser', 'bild:wasser', _g, ['mineralwasser', 'sprudel', 'sprudelwasser', 'medium', 'wasser medium', 'wasserkasten', 'kasten wasser', 'selters', 'tafelwasser']),
    Grundartikel('Stilles Wasser', 'bild:wasser', _g, ['wasser still', 'volvic']),
    Grundartikel('Saft', 'bild:saft', _g, ['nektar', 'direktsaft', 'fruchtsaft', 'kirschsaft', 'ananassaft', 'johannisbeersaft', 'gemüsesaft', 'cranberrysaft']),
    Grundartikel('Orangensaft', 'bild:orangensaft', _g, ['o-saft', 'hohes c']),
    Grundartikel('Apfelsaft', 'bild:apfelsaft', _g, ['naturtrüber apfelsaft']),
    Grundartikel('Multivitaminsaft', 'bild:saft', _g, ['multisaft', 'multivitamin']),
    Grundartikel('Traubensaft', 'bild:saft', _g),
    Grundartikel('Tomatensaft', 'bild:saft', _g),
    Grundartikel('Kindersaft', 'bild:saft', _g, ['capri-sonne', 'trinkpäckchen', 'durstlöscher', 'saftpäckchen']),
    Grundartikel('Smoothie', 'bild:saft', _g, ['smoothies', 'ingwer-shot', 'ingwershot']),
    Grundartikel('Apfelschorle', 'bild:limonade', _g, ['schorle', 'saftschorle', 'rhabarberschorle']),
    Grundartikel('Cola', 'bild:cola', _g, ['coca-cola', 'pepsi']),
    Grundartikel('Cola Zero', 'bild:cola', _g, ['cola light', 'light cola', 'coke zero']),
    Grundartikel('Limonade', 'bild:limonade', _g, ['limo', 'fanta', 'sprite', 'orangenlimonade', 'zitronenlimonade', 'bionade', 'brause']),
    Grundartikel('Spezi', 'bild:cola', _g, ['cola-mix', 'colamix', 'mezzo mix']),
    Grundartikel('Eistee', 'bild:limonade', _g, ['ice tea', 'eistee pfirsich', 'eistee zitrone']),
    Grundartikel('Tonic Water', 'bild:limonade', _g, ['tonic', 'bitter lemon', 'ginger ale', 'ginger beer']),
    Grundartikel('Energydrink', 'bild:energydrink', _g, ['energy drink', 'red bull', 'monster', 'energy']),
    Grundartikel('Sportgetränk', 'bild:limonade', _g, ['iso drink', 'isogetränk', 'isotonisches getränk', 'vitaminwasser', 'brausetabletten']),
    Grundartikel('Kokoswasser', 'bild:saft', _g, ['aloe-vera-saft']),
    Grundartikel('Getränkesirup', 'bild:sirup', _g, ['sirup getränk', 'sodastream sirup', 'holundersirup', 'himbeersirup', 'grenadine']),
    Grundartikel('CO2-Zylinder', 'bild:co2-zylinder', _g, ['sodastream', 'co2', 'kohlensäurezylinder']),
    Grundartikel('Bier', 'bild:bier', _g, ['pils', 'helles', 'kasten bier', 'bierkasten', 'export', 'pilsener', 'kellerbier', 'kölsch', 'dosenbier', 'schwarzbier']),
    Grundartikel('Weizenbier', 'bild:bier', _g, ['weißbier', 'hefeweizen', 'weizen']),
    Grundartikel('Radler', 'bild:bier', _g, ['alster', 'biermischgetränk']),
    Grundartikel('Alkoholfreies Bier', 'bild:bier', _g, ['malzbier', 'bier alkoholfrei']),
    Grundartikel('Wein', 'bild:wein', _g, ['tischwein', 'kochwein', 'weinschorle']),
    Grundartikel('Rotwein', 'bild:wein', _g),
    Grundartikel('Weißwein', 'bild:weisswein', _g, ['riesling', 'grauburgunder', 'chardonnay']),
    Grundartikel('Roséwein', 'bild:rosewein', _g, ['rosé']),
    Grundartikel('Sekt', 'bild:sekt', _g, ['prosecco', 'champagner', 'secco', 'crémant', 'schaumwein']),
    Grundartikel('Glühwein', 'bild:wein', _g, ['kinderpunsch', 'punsch', 'eierpunsch']),
    Grundartikel('Cider', 'bild:limonade', _g, ['apfelwein', 'most', 'federweißer']),
    Grundartikel('Spirituosen', 'bild:spirituosen', _g, ['schnaps', 'whisky', 'whiskey', 'rum', 'korn', 'tequila', 'cognac', 'weinbrand', 'ouzo', 'raki', 'obstler']),
    Grundartikel('Wodka', 'bild:spirituosen', _g, ['vodka']),
    Grundartikel('Gin', 'bild:spirituosen', _g),
    Grundartikel('Likör', 'bild:spirituosen', _g, ['eierlikör', 'baileys', 'jägermeister', 'amaretto', 'limoncello', 'kräuterlikör']),
    Grundartikel('Aperitif', 'bild:spirituosen', _g, ['aperol', 'campari', 'martini', 'wermut', 'cocktails', 'hugo']),
    Grundartikel('Kaffee', 'bild:kaffee', _g, ['gemahlener kaffee', 'filterkaffee', 'kaffeepulver', 'entkoffeinierter kaffee']),
    Grundartikel('Kaffeebohnen', 'bild:kaffeebohnen', _g, ['ganze bohnen']),
    Grundartikel('Espresso', 'bild:kaffeebohnen', _g, ['espressobohnen']),
    Grundartikel('Kaffeepads', 'bild:kaffeepads', _g, ['pads', 'senseo']),
    Grundartikel('Kaffeekapseln', 'bild:kaffeepads', _g, ['kapseln', 'nespresso', 'dolce gusto', 'tassimo']),
    Grundartikel('Instantkaffee', 'bild:kaffeebohnen', _g, ['löslicher kaffee', 'nescafé']),
    Grundartikel('Cappuccino', 'bild:kaffee', _g, ['cappuccinopulver', 'latte macchiato', 'milchschaumpulver']),
    Grundartikel('Getreidekaffee', 'bild:kaffeebohnen', _g, ['malzkaffee', 'landkaffee', 'muckefuck']),
    Grundartikel('Tee', 'bild:tee', _g, ['teebeutel', 'loser tee', 'chai', 'chai tee', 'ostfriesentee']),
    Grundartikel('Schwarzer Tee', 'bild:tee', _g, ['schwarztee', 'earl grey', 'darjeeling']),
    Grundartikel('Grüner Tee', 'bild:kraeutertee', _g, ['weißer tee', 'matcha']),
    Grundartikel('Kräutertee', 'bild:kraeutertee', _g, ['ingwertee', 'fencheltee', 'salbeitee', 'brennnesseltee', 'rooibostee', 'bauchtee', 'erkältungstee', 'schlaftee']),
    Grundartikel('Früchtetee', 'bild:tee', _g, ['hagebuttentee', 'apfeltee']),
    Grundartikel('Pfefferminztee', 'bild:kraeutertee', _g, ['minztee']),
    Grundartikel('Kamillentee', 'bild:kraeutertee', _g),
    Grundartikel('Kakao', 'bild:kakao', _g, ['kakaopulver', 'kaba', 'trinkschokolade', 'heiße schokolade', 'nesquik', 'ovomaltine']),
    Grundartikel('Proteinpulver', 'bild:proteinpulver', _g, ['eiweißpulver', 'whey', 'proteinshake', 'eiweißshake', 'trinkmahlzeit']),
    // ── Papier & Hygiene ──────────────────────────────────────────────────────
    Grundartikel('Toilettenpapier', 'bild:toilettenpapier', _d, ['klopapier', 'klorolle', 'wc-papier', 'klorollen']),
    Grundartikel('Feuchtes Toilettenpapier', 'bild:feuchttuecher', _d, ['feuchttücher klo', 'feuchtes klopapier']),
    Grundartikel('Küchenrolle', 'bild:kuechenrolle', _d, ['küchenpapier', 'haushaltsrolle', 'zewa', 'küchentücher', 'küchenkrepp']),
    Grundartikel('Taschentücher', 'bild:taschentuecher', _d, ['tempo', 'tempos', 'papiertaschentücher']),
    Grundartikel('Kosmetiktücher', 'bild:taschentuecher', _d, ['taschentuchbox']),
    Grundartikel('Servietten', 'bild:servietten', _d, ['serviette', 'papierservietten']),
    Grundartikel('Zahnpasta', 'bild:zahnpasta', _d, ['zahncreme', 'zahngel', 'kinderzahnpasta']),
    Grundartikel('Zahnbürste', 'bild:zahnbuerste', _d, ['zahnbürsten', 'handzahnbürste']),
    Grundartikel('Aufsteckbürsten', 'bild:zahnbuerste', _d, ['bürstenköpfe', 'zahnbürstenköpfe']),
    Grundartikel('Zahnseide', 'bild:mundspuelung', _d, ['interdentalbürsten', 'zahnzwischenraumbürsten', 'zahnpflege']),
    Grundartikel('Mundspülung', 'bild:mundspuelung', _d, ['mundwasser', 'mundspray']),
    Grundartikel('Gebissreiniger', 'bild:mundspuelung', _d, ['haftcreme', 'corega tabs', 'kukident']),
    Grundartikel('Duschgel', 'bild:duschgel', _d, ['duschbad', 'pflegedusche', 'duschcreme', 'waschlotion', 'duschöl']),
    Grundartikel('Schaumbad', 'bild:duschgel', _d, ['badezusatz', 'badesalz', 'badeschaum', 'badekugel']),
    Grundartikel('Shampoo', 'bild:shampoo', _d, ['haarshampoo', 'trockenshampoo', 'anti-schuppen-shampoo']),
    Grundartikel('Haarspülung', 'bild:shampoo', _d, ['spülung', 'conditioner', 'haarkur', 'haaröl']),
    Grundartikel('Haarstyling', 'bild:spraydose', _d, ['haarpflege', 'haarspray', 'haargel', 'haarwachs', 'schaumfestiger']),
    Grundartikel('Haarfarbe', 'bild:kosmetik', _d, ['haartönung', 'tönung', 'blondierung']),
    Grundartikel('Haargummis', 'bild:haargummis', _d, ['haarspangen', 'haarklammern', 'haarbürste', 'kamm']),
    Grundartikel('Seife', 'bild:seife', _d, ['handseife', 'flüssigseife', 'seifenspender', 'stückseife', 'seife nachfüllbeutel']),
    Grundartikel('Desinfektionsmittel', 'bild:hausapotheke', _d, ['handdesinfektion', 'desinfektionstücher', 'desinfektionsspray']),
    Grundartikel('Deo', 'bild:deo', _d, ['deodorant', 'deospray', 'deoroller', 'antitranspirant']),
    Grundartikel('Creme', 'bild:creme', _d, ['hautcreme', 'vaseline', 'melkfett']),
    Grundartikel('Bodylotion', 'bild:creme', _d, ['lotion', 'körpercreme', 'körperlotion']),
    Grundartikel('Handcreme', 'bild:creme', _d),
    Grundartikel('Gesichtscreme', 'bild:creme', _d, ['tagescreme', 'nachtcreme', 'gesichtspflege', 'augencreme', 'anti-falten-creme']),
    Grundartikel('Gesichtsreinigung', 'bild:creme', _d, ['mizellenwasser', 'waschgel', 'gesichtswasser', 'abschminktücher', 'make-up entferner', 'gesichtsmaske', 'peeling']),
    Grundartikel('Lippenpflege', 'bild:kosmetik', _d, ['labello', 'lippenbalsam', 'lippenpflegestift']),
    Grundartikel('Sonnencreme', 'bild:sonnencreme', _d, ['sonnenmilch', 'sonnenspray', 'after sun', 'sonnenschutz']),
    Grundartikel('Mückenschutz', 'bild:spraydose', _d, ['insektenschutz', 'insektenspray', 'mückenspray', 'zeckenspray', 'autan']),
    Grundartikel('Schminke', 'bild:kosmetik', _d, ['make-up', 'make up', 'mascara', 'wimperntusche', 'lippenstift', 'puder', 'lidschatten', 'kosmetik', 'concealer']),
    Grundartikel('Nagellack', 'bild:kosmetik', _d, ['nagellackentferner', 'nagelfeile', 'nagelschere']),
    Grundartikel('Parfum', 'bild:kosmetik', _d, ['parfüm', 'eau de toilette', 'aftershave', 'after shave', 'rasierwasser']),
    Grundartikel('Rasierer', 'bild:rasierer', _d, ['einwegrasierer', 'nassrasierer']),
    Grundartikel('Rasierklingen', 'bild:rasierer', _d, ['ersatzklingen', 'gillette']),
    Grundartikel('Rasierschaum', 'bild:spraydose', _d, ['rasiergel', 'rasiercreme', 'enthaarungscreme', 'wachsstreifen']),
    Grundartikel('Wattepads', 'bild:watte', _d, ['abschminkpads', 'watte']),
    Grundartikel('Wattestäbchen', 'bild:watte', _d, ['ohrenstäbchen', 'q-tips']),
    Grundartikel('Damenhygiene', 'bild:damenhygiene', _d, ['binden', 'damenbinden', 'periodenslip', 'monatshygiene']),
    Grundartikel('Tampons', 'bild:damenhygiene', _d, ['tampon', 'menstruationstasse', 'o.b.']),
    Grundartikel('Slipeinlagen', 'bild:damenhygiene', _d, ['inkontinenzeinlagen', 'inkontinenz']),
    Grundartikel('Kondome', 'bild:kondome', _d, ['kondom', 'gleitgel', 'schwangerschaftstest']),
    // ── Gesundheit ────────────────────────────────────────────────────────────
    Grundartikel('Pflaster', 'bild:hausapotheke', _d, ['verbandszeug', 'verband', 'blasenpflaster', 'mullbinden', 'wundsalbe', 'tape']),
    Grundartikel('Schmerztabletten', 'bild:hausapotheke', _d, ['kopfschmerztabletten', 'ibuprofen', 'paracetamol', 'aspirin', 'medikamente', 'tabletten', 'medizin']),
    Grundartikel('Nasenspray', 'bild:hausapotheke', _d, ['meerwasserspray']),
    Grundartikel('Halstabletten', 'bild:hausapotheke', _d, ['halsschmerztabletten', 'hustensaft', 'hustenlöser', 'erkältungsmittel', 'erkältungsbad']),
    Grundartikel('Vitamine', 'bild:hausapotheke', _d, ['vitamin c', 'vitamin d', 'magnesium', 'zink', 'eisentabletten', 'nahrungsergänzung', 'omega 3']),
    Grundartikel('Kontaktlinsenlösung', 'bild:hausapotheke', _d, ['kontaktlinsenmittel', 'kontaktlinsen', 'augentropfen']),
    Grundartikel('Ohrstöpsel', 'bild:hausapotheke', _d, ['ohropax']),
    Grundartikel('Einmalhandschuhe', 'bild:gummihandschuhe', _d, ['latexhandschuhe']),
    Grundartikel('Fieberthermometer', 'bild:hausapotheke', _d, ['corona-test', 'schnelltest', 'mundschutz']),
    // ── Putzen & Waschen ──────────────────────────────────────────────────────
    Grundartikel('Spülmittel', 'bild:spuelmittel', _d, ['spüli', 'pril', 'handspülmittel', 'geschirrspülmittel', 'fairy']),
    Grundartikel('Spülmaschinentabs', 'bild:spuelmaschinentabs', _d, ['geschirrspültabs', 'tabs', 'somat', 'finish', 'spülmaschinenpulver']),
    Grundartikel('Klarspüler', 'bild:klarspueler', _d),
    Grundartikel('Spülmaschinensalz', 'bild:spezialsalz', _d, ['regeneriersalz', 'spülmaschinenreiniger', 'maschinenpfleger']),
    Grundartikel('Schwämme', 'bild:schwaemme', _d, ['schwamm', 'spülschwamm', 'topfreiniger', 'topfschwämme', 'stahlwolle', 'schmutzradierer']),
    Grundartikel('Spültücher', 'bild:schwaemme', _d, ['spültuch', 'putzlappen', 'mikrofasertuch', 'mikrofasertücher', 'schwammtücher', 'putztücher', 'staubtuch', 'bodentuch', 'lappen', 'wischtücher']),
    Grundartikel('Spülbürste', 'bild:besen', _d, ['spülbürsten', 'klobürste', 'wc-bürste']),
    Grundartikel('Gummihandschuhe', 'bild:gummihandschuhe', _d, ['putzhandschuhe', 'spülhandschuhe', 'haushaltshandschuhe']),
    Grundartikel('Besen', 'bild:besen', _d, ['handfeger', 'kehrblech', 'wischmopp', 'wischer', 'staubwedel', 'putzeimer', 'eimer', 'fensterabzieher']),
    Grundartikel('Reiniger', 'bild:allzweckreiniger', _d, ['allzweckreiniger', 'putzmittel', 'neutralreiniger', 'essigreiniger', 'meister proper', 'küchenreiniger', 'sagrotan']),
    Grundartikel('Badreiniger', 'bild:badreiniger', _d, ['duschreiniger', 'kalkreiniger', 'schimmelentferner', 'schimmelspray']),
    Grundartikel('Glasreiniger', 'bild:glasreiniger', _d, ['fensterreiniger']),
    Grundartikel('Bodenreiniger', 'bild:bodenreiniger', _d, ['wischpflege', 'parkettpflege', 'holzpflege', 'möbelpolitur']),
    Grundartikel('Fettlöser', 'bild:allzweckreiniger', _d, ['backofenreiniger', 'grillreiniger', 'edelstahlreiniger', 'ceranfeldreiniger', 'scheuermilch']),
    Grundartikel('Entkalker', 'bild:entkalker', _d, ['zitronensäure']),
    Grundartikel('Abflussreiniger', 'bild:allzweckreiniger', _d, ['rohrreiniger', 'abflussfrei']),
    Grundartikel('WC-Reiniger', 'bild:wc-reiniger', _d, ['wc reiniger', 'wc-ente', 'domestos', 'kloreiniger', 'toilettenreiniger']),
    Grundartikel('WC-Steine', 'bild:wc-reiniger', _d, ['klostein', 'klosteine', 'wc-stein', 'wc-duftspüler']),
    Grundartikel('Waschmittel', 'bild:waschmittel', _d, ['vollwaschmittel', 'flüssigwaschmittel', 'waschpulver', 'persil', 'ariel', 'pods', 'caps']),
    Grundartikel('Colorwaschmittel', 'bild:colorwaschmittel', _d, ['buntwaschmittel', 'schwarzwaschmittel']),
    Grundartikel('Feinwaschmittel', 'bild:waschmittel', _d, ['wollwaschmittel', 'sportwaschmittel']),
    Grundartikel('Weichspüler', 'bild:weichspueler', _d, ['lenor', 'wäscheduft', 'wäscheparfüm']),
    Grundartikel('Hygienespüler', 'bild:weichspueler', _d, ['sagrotan wäsche']),
    Grundartikel('Fleckenentferner', 'bild:allzweckreiniger', _d, ['fleckensalz', 'vanish', 'gallseife', 'bleichmittel', 'entfärber', 'farbfangtücher']),
    Grundartikel('Wäscheklammern', 'bild:waescheklammern', _d, ['wäscheleine', 'bügelwasser', 'destilliertes wasser', 'wäschenetz']),
    Grundartikel('Raumduft', 'bild:spraydose', _d, ['lufterfrischer', 'raumspray', 'duftstäbchen', 'febreze', 'textilerfrischer']),
    Grundartikel('Staubsaugerbeutel', 'bild:staubsaugerbeutel', _d),
    Grundartikel('Insektenmittel', 'bild:spraydose', _d, ['ameisenköder', 'fliegenfänger', 'mottenpapier', 'mottenkugeln', 'insektenvernichter', 'mausefalle']),
    // ── Haushalt ──────────────────────────────────────────────────────────────
    Grundartikel('Müllbeutel', 'bild:muellbeutel', _d, ['müllsäcke', 'müllsack', 'mülltüten', 'abfallbeutel', 'restmüllbeutel']),
    Grundartikel('Biobeutel', 'bild:muellbeutel', _d, ['biomüllbeutel', 'kompostbeutel']),
    Grundartikel('Gelbe Säcke', 'bild:gelber-sack', _d, ['gelber sack']),
    Grundartikel('Alufolie', 'bild:alufolie', _d, ['aluminiumfolie', 'grillschalen', 'aluschalen']),
    Grundartikel('Frischhaltefolie', 'bild:alufolie', _d, ['klarsichtfolie']),
    Grundartikel('Backpapier', 'bild:backpapier', _d, ['backfolie']),
    Grundartikel('Muffinförmchen', 'bild:muffinfoermchen', _d, ['papierförmchen', 'backförmchen']),
    Grundartikel('Gefrierbeutel', 'bild:gefrierbeutel', _d, ['zipbeutel', 'allzweckbeutel', 'bratschlauch', 'eiswürfelbeutel']),
    Grundartikel('Butterbrotpapier', 'bild:backpapier', _d, ['butterbrottüten', 'brottüten']),
    Grundartikel('Brotdose', 'bild:vorratsdosen', _d, ['brotdosen', 'frischhaltedose', 'frischhaltedosen', 'vorratsdosen', 'tupperdose']),
    Grundartikel('Kaffeefilter', 'bild:kaffeefilter', _d, ['filtertüten', 'teefilter']),
    Grundartikel('Wasserfilter', 'bild:wasserfilter', _d, ['filterkartuschen', 'brita']),
    Grundartikel('Einmachgläser', 'bild:vorratsdosen', _d, ['einmachglas', 'gummiringe']),
    Grundartikel('Zahnstocher', 'bild:zahnstocher', _d, ['schaschlikspieße holz', 'holzspieße', 'spieße holz']),
    Grundartikel('Partygeschirr', 'bild:partybedarf', _d, ['pappteller', 'pappbecher', 'strohhalme', 'trinkhalme', 'partybedarf', 'plastikbecher', 'einwegbesteck', 'einweggeschirr']),
    Grundartikel('Luftballons', 'bild:partybedarf', _d, ['luftballon', 'girlande', 'partydeko', 'wunderkerzen', 'geburtstagskerzen']),
    Grundartikel('Kerzen', 'bild:kerzen', _d, ['kerze', 'duftkerzen', 'stumpenkerzen']),
    Grundartikel('Teelichter', 'bild:kerzen', _d, ['teelicht']),
    Grundartikel('Feuerzeug', 'bild:kerzen', _d, ['streichhölzer', 'feuerzeuge', 'streichholz']),
    Grundartikel('Batterien', 'bild:elektro', _d, ['batterie', 'akkus', 'aa batterien', 'aaa batterien', 'knopfzellen']),
    Grundartikel('Glühbirne', 'bild:elektro', _d, ['leuchtmittel', 'led lampe', 'glühbirnen', 'led-lampe']),
    Grundartikel('Verlängerungskabel', 'bild:elektro', _d, ['steckdosenleiste', 'ladekabel']),
    Grundartikel('Klebeband', 'bild:schreibwaren', _d, ['tesafilm', 'tesa', 'paketband', 'packband', 'panzertape']),
    Grundartikel('Kleber', 'bild:schreibwaren', _d, ['sekundenkleber', 'klebstoff', 'alleskleber', 'klebestift', 'uhu']),
    Grundartikel('Grillkohle', 'bild:grillkohle', _d, ['holzkohle', 'briketts', 'kohle', 'grillbriketts']),
    Grundartikel('Grillanzünder', 'bild:grillkohle', _d, ['anzünder', 'kaminholz', 'brennholz', 'brennspiritus']),
    Grundartikel('Blumen', 'bild:blumen', _d, ['blumenstrauß', 'rosen', 'tulpen', 'schnittblumen', 'zimmerpflanze']),
    Grundartikel('Blumenerde', 'bild:blumenerde', _d, ['pflanzenerde', 'dünger', 'blumendünger', 'blumentopf', 'erde']),
    Grundartikel('Blumensamen', 'bild:blumenerde', _d, ['saatgut', 'samen']),
    Grundartikel('Geschenk', 'bild:geschenk', _d, ['geschenkgutschein', 'gutschein', 'spielzeug']),
    Grundartikel('Geschenkpapier', 'bild:geschenk', _d, ['geschenktüte', 'geschenkband']),
    Grundartikel('Glückwunschkarte', 'bild:geschenk', _d, ['karte', 'geburtstagskarte', 'grußkarte']),
    Grundartikel('Zeitschrift', 'bild:schreibwaren', _d, ['zeitung', 'fernsehzeitung', 'zeitschriften', 'buch']),
    Grundartikel('Stifte', 'bild:schreibwaren', _d, ['kugelschreiber', 'bleistift', 'filzstifte', 'buntstifte', 'radiergummi']),
    Grundartikel('Schulheft', 'bild:schreibwaren', _d, ['schreibblock', 'block', 'hefte', 'notizbuch', 'collegeblock', 'collegeblöcke']),
    Grundartikel('Druckerpapier', 'bild:schreibwaren', _d, ['kopierpapier', 'druckerpatronen', 'druckerpatrone', 'briefumschläge', 'briefmarken']),
    Grundartikel('Schuhpflege', 'bild:kleidung-pflege', _d, ['schuhcreme', 'imprägnierspray', 'einlegesohlen', 'schnürsenkel']),
    Grundartikel('Socken', 'bild:kleidung-pflege', _d, ['strümpfe', 'strumpfhose', 'unterwäsche', 'feinstrumpfhose']),
    Grundartikel('Nähzeug', 'bild:kleidung-pflege', _d, ['nähgarn', 'sicherheitsnadeln', 'knöpfe']),
    Grundartikel('Scheibenreiniger', 'bild:glasreiniger', _d, ['frostschutz', 'scheibenfrostschutz', 'eiskratzer', 'motoröl', 'scheibenwischwasser']),
    Grundartikel('Streusalz', 'bild:spezialsalz', _d, ['streugut']),
    Grundartikel('Zigaretten', 'bild:zigaretten', _d, ['tabak', 'kippen', 'blättchen', 'drehtabak']),
    Grundartikel('Pfand', 'bild:pfand', _d, ['pfandflaschen', 'leergut', 'pfandflaschen wegbringen']),
    // ── Baby ──────────────────────────────────────────────────────────────────
    Grundartikel('Windeln', 'bild:windeln', _k, ['windel', 'pampers', 'pants', 'schwimmwindeln', 'höschenwindeln']),
    Grundartikel('Feuchttücher', 'bild:feuchttuecher', _k, ['babytücher', 'pflegetücher', 'babyfeuchttücher']),
    Grundartikel('Babymilch', 'bild:babymilch', _k, ['milchpulver', 'pre-milch', 'folgemilch', 'säuglingsmilch', 'kindermilch', 'pre milch', 'hipp milch']),
    Grundartikel('Babynahrung', 'bild:babynahrung', _k, ['babykost', 'babyessen']),
    Grundartikel('Babybrei', 'bild:babynahrung', _k, ['gläschen', 'breigläschen', 'milchbrei', 'getreidebrei', 'babygläschen']),
    Grundartikel('Quetschies', 'bild:babynahrung', _k, ['quetschie', 'quetschbeutel', 'fruchtpüree']),
    Grundartikel('Babysnacks', 'bild:babynahrung', _k, ['babykekse', 'hirsekringel', 'maisstangen']),
    Grundartikel('Babypflege', 'bild:creme', _k, ['babyöl', 'babyshampoo', 'babycreme', 'babybad']),
    Grundartikel('Wundschutzcreme', 'bild:creme', _k, ['penatencreme', 'babypuder']),
    Grundartikel('Schnuller', 'bild:schnuller', _k, ['babyflasche', 'babyflaschen', 'sauger', 'stilleinlagen', 'wickelunterlagen']),
    // ── Tier ──────────────────────────────────────────────────────────────────
    Grundartikel('Katzenfutter', 'bild:katzenfutter', _h, ['whiskas', 'felix']),
    Grundartikel('Katzennassfutter', 'bild:katzenfutter', _h, ['nassfutter']),
    Grundartikel('Katzentrockenfutter', 'bild:katzentrockenfutter', _h, ['trockenfutter']),
    Grundartikel('Katzensnacks', 'bild:tiersnacks', _h, ['katzenmilch', 'katzenleckerli']),
    Grundartikel('Katzenstreu', 'bild:streu', _h, ['streu']),
    Grundartikel('Hundefutter', 'bild:hundefutter', _h, ['hundenassfutter', 'hundetrockenfutter', 'pedigree']),
    Grundartikel('Hundesnacks', 'bild:tiersnacks', _h, ['kauknochen', 'leckerli', 'hundeleckerli', 'kaustangen', 'hundekekse']),
    Grundartikel('Hundekotbeutel', 'bild:muellbeutel', _h, ['kotbeutel', 'hundebeutel']),
    Grundartikel('Vogelfutter', 'bild:kleintierfutter', _h, ['meisenknödel', 'sittichfutter', 'sonnenblumenkerne vögel', 'vogelsand']),
    Grundartikel('Nagerfutter', 'bild:kleintierfutter', _h, ['kaninchenfutter', 'hamsterfutter', 'meerschweinchenfutter']),
    Grundartikel('Kleintierstreu', 'bild:streu', _h, ['heu', 'stroh', 'einstreu']),
    Grundartikel('Fischfutter', 'bild:kleintierfutter', _h),
    Grundartikel('Tierfutter', 'bild:gruppe-tier', _h, ['haustierbedarf', 'flohmittel', 'zeckenmittel']),
  ];

  // ── Erkennung ────────────────────────────────────────────────────────────

  static Map<String, Grundartikel>? _index;
  static List<String>? _suffixKeys;

  /// Klein, Umlaute als ae/oe/ue, ß als ss, Akzente weg, "Soße" wie "Sauce".
  /// So findet "sau" auch Sauerkraut und "mo" auch Möhren.
  static String normalize(String s) {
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
        map.putIfAbsent(normalize(k), () => a);
      }
    }
    for (final a in all) {
      for (final k in [a.name, ...a.synonyms]) {
        for (final f in _forms(normalize(k))) {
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
    var t = normalize(text);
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
    final q = normalize(query);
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
    final t = normalize(text);
    return _byKey[t.startsWith('bio ') ? t.substring(4) : t];
  }

  /// Der Alltagsartikel hinter einem Katalogprodukt ("Frische Vollmilch" mit
  /// Suchwort "milch" → Milch), oder null. [name] ohne Größe (genericName).
  static Grundartikel? ofProduct(String name, List<String> aliases) {
    final direct = exact(name);
    if (direct != null) return direct;
    for (final a in aliases) {
      final hit = exact(a);
      if (hit != null) return hit;
    }
    // "Skyr Vanille": das erste bekannte Wort sagt, was es ist
    for (final w in name.split(' ')) {
      final hit = exact(w);
      if (hit != null) return hit;
    }
    return find(name);
  }

  /// true, wenn das Produkt mit diesem Namen und diesen Suchwörtern der
  /// Artikel ist. "Brauner Zucker" ist nicht "Weißer Haushaltszucker", und
  /// Fleisch ist nicht vegan. null = lässt sich nicht sagen.
  bool? isProduct(String productName, List<String> aliases) {
    final name = normalize(productName);
    if (category == _f && name.contains('vegan') && !normalize(this.name).contains('veg')) {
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
    if (category == _g && RegExp('^(bio )?${RegExp.escape(normalize(this.name))} ').hasMatch(name)) return true;
    // Der allgemeine Artikel umfasst den genaueren: Joghurt → Griechischer Joghurt
    final own = normalize(this.name);
    return kinds.any((k) => k == this.name || normalize(k).contains(own));
  }

  /// true, wenn die Eingabe Name oder Synonym genau trifft oder der Name so
  /// beginnt, auch mit einem Tippfehler im Namen. Dann gehört der Artikel nach oben, vor ungefähre Preis-Treffer.
  /// Mit [typos] = false zählt nur, was ohne Tippfehler passt.
  bool matchesStart(String query, {bool typos = true}) {
    final q = normalize(query);
    if (q.length < 3) return false;
    if ((_rank(q, [normalize(name), ...synonyms.map(normalize)]) ?? 9) <= 2) return true;
    return typos && q.length >= 4 && _oneTypo(q, normalize(name));
  }

  static List<(Grundartikel, List<String>)>? _keysCache;
  static List<(Grundartikel, List<String>)> get _searchKeys => _keysCache ??= [
        for (final a in all) (a, [normalize(a.name), ...a.synonyms.map(normalize)]),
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
