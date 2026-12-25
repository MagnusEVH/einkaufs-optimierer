// Universeller Bon-Leser: Tankstellen, Mengen mit Einheit, unbekannte Läden.
const assert = require('assert');
const path = require('path');
const { parseReceipt } = require(path.join(__dirname, '../app/web/bon/parse.js'));

const by = (r, t) => r.items.find((i) => i.title === t);

// Aral, eine Zeile je Produkt
const aral = parseReceipt(`
ARAL Tankstelle
Musterstr. 5
55411 Bingen
Säule 3
Super E10 45,32 l x 1,799 EUR/l 81,53 A
Kaffee to go 2,50 A
Summe EUR 84,03
girocard
Kartenzahlung 84,03
MwSt A 19% 13,42
Netto 70,61
TA-Nr 123456
Datum: 05.12.2026 08:15
`);
assert.strictEqual(aral.chain, 'other');
assert.strictEqual(aral.merchant, 'Aral');
assert.strictEqual(aral.items.length, 2);
const e10 = by(aral, 'Super E10');
assert.ok(e10, 'Super E10 fehlt');
assert.strictEqual(e10.quantity, 45.32);
assert.strictEqual(e10.unit, 'l');
assert.strictEqual(e10.unit_price_mills, 1799);
assert.strictEqual(e10.line_cents, 8153);
assert.strictEqual(e10.category, 'tanken');
assert.strictEqual(by(aral, 'Kaffee to go').category, undefined);
assert.strictEqual(aral.total_cents, 8403);
assert.strictEqual(aral.items_sum_cents, aral.total_cents);

// Shell, zwei Zeilen: Produkt mit Summe, darunter Menge und Literpreis
const shell = parseReceipt(`
Shell Station
Zapfsäule 4
Diesel 62,10 A
52,07 l * 1,193 EUR/l
Pumpe 4
Summe 62,10
Bonnr 4711
USt-IdNr DE123456789
Datum 12.11.2026
`);
assert.strictEqual(shell.merchant, 'Shell');
assert.strictEqual(shell.items.length, 1);
assert.strictEqual(shell.items[0].title, 'Diesel');
assert.strictEqual(shell.items[0].quantity, 52.07);
assert.strictEqual(shell.items[0].unit, 'l');
assert.strictEqual(shell.items[0].unit_price_mills, 1193);
assert.strictEqual(shell.items[0].line_cents, 6210);
assert.strictEqual(shell.items[0].category, 'tanken');
assert.strictEqual(shell.items_sum_cents, shell.total_cents);

// OCR-Fehler: "l,799", Punkt statt Komma, großes L
const ocr = parseReceipt(`
JET
Tankstelle Süd
Super E5 45.32 L x l,799 EUR/l 81.53 A
Summe 81.53
`);
assert.strictEqual(ocr.merchant, 'JET');
assert.strictEqual(ocr.items.length, 1);
assert.strictEqual(ocr.items[0].quantity, 45.32);
assert.strictEqual(ocr.items[0].unit_price_mills, 1799);
assert.strictEqual(ocr.items[0].line_cents, 8153);
assert.strictEqual(ocr.items_sum_cents, ocr.total_cents);

// Nur Menge "45,32 Ltr" unter dem Produkt, Preis 2 Nachkommastellen, V-Power
const ltr = parseReceipt(`
Esso Station
V-Power Diesel 70,00 B
45,32 Ltr
Summe 70,00
`);
assert.strictEqual(ltr.merchant, 'Esso');
assert.strictEqual(ltr.items[0].quantity, 45.32);
assert.strictEqual(ltr.items[0].unit, 'l');
assert.strictEqual(ltr.items[0].category, 'tanken');
assert.strictEqual(ltr.items[0].unit_price_mills, undefined);

// Gewicht in Gramm, Preis je kg
const gram = parseReceipt(`
Edeka Markt
Käse Gouda 2,38 B
452 g x 5,28 EUR/kg
Kaffee 500g 4,99 B
Summe 7,37
`);
assert.strictEqual(gram.chain, 'edeka');
assert.strictEqual(gram.merchant, null);
const kaese = by(gram, 'Käse Gouda');
assert.strictEqual(kaese.unit, 'kg');
assert.strictEqual(kaese.quantity, 0.452);
assert.strictEqual(kaese.unit_price_mills, 5280);
assert.strictEqual(kaese.line_cents, 238);
assert.strictEqual(by(gram, 'Kaffee 500g').quantity, 1);
assert.strictEqual(by(gram, 'Kaffee 500g').unit, undefined);

// Dreistellige Stückzahl
const many = parseReceipt(`
Getränke Abholmarkt
Mineralwasser 120 x 0,45 54,00 A
Summe 54,00
`);
assert.strictEqual(many.items[0].quantity, 120);
assert.strictEqual(many.items[0].unit, 'stk');
assert.strictEqual(many.items[0].unit_price_mills, 450);
assert.strictEqual(many.items[0].line_cents, 5400);

// "2 Stk x 0,99" liefert Stück und Preis je Stück in Tausendstel
const stk = parseReceipt('REWE\nH-Milch 1,98 B\n  2 Stk x 0,99\nSUMME 1,98');
assert.strictEqual(stk.items[0].quantity, 2);
assert.strictEqual(stk.items[0].unit, 'stk');
assert.strictEqual(stk.items[0].unit_price_mills, 990);
assert.strictEqual(stk.merchant, null);

// Unbekannter Laden: Name aus der ersten brauchbaren Zeile
const bakery = parseReceipt(`
Kassenbon
BÄCKEREI SCHMIDT
Hauptstr. 12
Brötchen 1,20 A
Kaffee 2,80 A
Summe 4,00
`);
assert.strictEqual(bakery.chain, 'other');
assert.strictEqual(bakery.merchant, 'Bäckerei Schmidt');
assert.strictEqual(bakery.items.length, 2);
assert.strictEqual(bakery.items_sum_cents, bakery.total_cents);

console.log('✅ test_bon_universal: Tankstellen, Einheiten, 3-stellige Mengen, unbekannte Läden');
