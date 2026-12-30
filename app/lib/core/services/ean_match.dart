// app/lib/core/services/ean_match.dart
//
// Von Hand geprüfte Strichcodes je Katalogprodukt. Sie greifen dort, wo die
// Namensregeln in price_match.dart zu Recht nichts zuordnen: Tippfehler
// ("Nutelle"), Zusätze ("Mandeln, ganz | Back Family") oder Stückware ohne
// Größe (Eisbergsalat).
//
// Aufnehmen nur, wenn Ware, Sorte, Bio, Größe und Eigenmarke/Marke sicher
// passen. Im Zweifel weglassen: ein falscher Preis ist schlimmer als keiner.
// Nicht aufnehmen: Premium- und Regionallinien, die dänische Kette Netto
// (Strichcodes mit 5712…), Zero/Light statt Original, Packungen ohne bekannte
// Stückzahl. Nach jeder Änderung `matcherVersion` in price_match.dart erhöhen.
//
// Kandidaten finden: `offene-preise.json` vom Branch `preisdaten`.

/// Strichcode → Name im Katalog.
const eanToCatalogName = <String, String>{
  // Obst und Gemüse
  '4316268558259': 'Eisbergsalat', // Netto, Markttag
  '4311527910816': 'Eisbergsalat', // Netto, Markttag
  '42414766': 'Eisbergsalat', // Netto, In der Heimat
  '4037185707994': 'Eisbergsalat', // Netto, Gut Schwechow
  '4311527908974': 'Paprika Dreierpack 500g', // Netto, Markttag "Paprika Mix, Kl. I"
  '4388844240919': 'Bio Kartoffeln 1,5kg', // REWE Bio
  // Milch und Käse
  '4335619507586': 'Skyr Natur 500g', // Lidl, Milbona
  '20312114': 'Frische Vollmilch 3,5% 1L', // Norma, Landfein
  '4056489721604': 'Parmigiano Reggiano 200g', // Lidl, Milbona
  '20286057': 'Original Griechischer Feta 200g', // Norma, Meandros
  // Vorrat
  '8076802085738': 'Barilla Penne Rigate 500g', // Nr. 73
  '4008713713978': 'Schokomüsli 750g', // Kaufland, K-Classic
  // Süßes und Nüsse
  '4008400401621': 'Nutella Nuss-Nougat-Creme 450g',
  '4316268389792': 'Nuss-Nougat-Creme 400g', // Netto, Nussetti
  '4316268722452': 'Erdnussbutter Creamy 350g', // Netto, American Style
  '4061463767981': 'Mandeln naturbelassen 200g', // ALDI Nord, Back Family
  '4335619082960': 'Doppelkeks mit Kakaocreme 500g', // Lidl, Sondey
  // Getränke
  '4009300005841': 'Teekanne Kamille 20 Beutel', // 30 g = 20 x 1,5 g
  // Haushalt und Drogerie
  '4311536081897': 'Papiertaschentücher 30x10 Stück', // EDEKA, Gut & Günstig
  '4305615596556': 'Vollwaschmittel Pulver 20 WL', // Rossmann, Domol 1,35 kg
  '4311596018260': 'Zahnpasta Kräuter 125ml', // Netto, Diadent
  '26405834': 'Flüssigseife Nachfüllbeutel 1L', // REWE, Today
  '4316268704236': 'Flüssigseife Nachfüllbeutel 1L', // Netto, Pure & Basic
};
