// Ausgabenbuch: Der Bon-Leser (app/web/bon/parse.js) liefert neben den
// Artikeln auch Pfand, Leergut, Rabatt ohne Artikel und unlesbare Preiszeilen
// (extras). Zusammen ergeben sie den Endpreis.
const assert = require('assert');
const path = require('path');
const { parseReceipt } = require(path.join(__dirname, '../app/web/bon/parse.js'));

const sum = (r) => r.items.reduce((a, i) => a + i.line_cents, 0) + r.extras.reduce((a, e) => a + e.line_cents, 0);

// Pfand und Leergut als eigene Zeilen; Leergut wird NICHT vom Artikel davor abgezogen
const r = parseReceipt(`
REWE Markt GmbH
COCA COLA 1,5L       1,29 A
PFAND 0,25 EURO      0,25 A
MILCH 1L             1,19 B
LEERGUT             -0,75 A
SCHOKORIEGEL BAR     0,89 B
AKTION KAFFEE 500G   4,99 B
RABATT              -0,50 B
--------------------------
SUMME           EUR  7,36
Geg. BAR        EUR 10,00
Datum: 02.12.2026
`);
const titles = r.items.map((i) => i.title);
assert.deepStrictEqual(titles, ['COCA COLA 1,5L', 'MILCH 1L', 'SCHOKORIEGEL BAR', 'AKTION KAFFEE 500G']);
assert.strictEqual(r.items[1].line_cents, 119, 'Leergut nicht von der Milch abgezogen');
assert.strictEqual(r.items[3].line_cents, 449, 'Rabatt mit dem Artikel davor verrechnet');
assert.deepStrictEqual(r.extras.map((e) => [e.kind, e.line_cents]), [['pfand', 25], ['leergut', -75]]);
assert.strictEqual(r.total_cents, 736);
assert.strictEqual(sum(r), 736, 'Artikel + Pfand + Leergut = Endpreis');

// Rabatt ganz oben ohne Artikel und eine Zeile ohne lesbaren Text
const r2 = parseReceipt(`
LIDL
RABATT              -0,30
%& !!                2,00
BROT                 1,49
SUMME                3,19
`);
assert.deepStrictEqual(r2.extras.map((e) => e.kind).sort(), ['rabatt', 'unbekannt']);
assert.strictEqual(sum(r2), 319);

// Rabatt mit verschlucktem Minus wird verrechnet, kein Artikel (Prüfer-Fund 02.12.)
const r4 = parseReceipt(`
REWE
BUTTER              2,29
PREISVORTEIL        0,50
KAESE               3,49
AKTIONSRABATT       0,30
TEL 0611 12,34
SUMME               4,98
`);
assert.deepStrictEqual(r4.items.map((i) => [i.title, i.line_cents]), [['BUTTER', 179], ['KAESE', 319]]);
assert.deepStrictEqual(r4.extras, [], 'Telefonzeile ist keine unbekannte Ausgabe');

// Gegenprobe: ein Bon ohne Sonderzeilen hat leere extras
const r3 = parseReceipt('ALDI SÜD\nBUTTER 2,29\nSUMME 2,29');
assert.deepStrictEqual(r3.extras, []);
assert.strictEqual(r3.items.length, 1);

console.log('test_receipt_v2: ok');
