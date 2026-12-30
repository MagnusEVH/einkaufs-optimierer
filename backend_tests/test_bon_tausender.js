// Bon-Scan: Beträge ab 1.000 € mit Tausenderpunkt.
const assert = require('assert');
const path = require('path');
const { parseReceipt } = require(path.join(__dirname, '../app/web/bon/parse.js'));

const r = parseReceipt(`
MEDIA MARKT
WASCHMASCHINE     1.200,50 A
KABEL                 9,99 A
FERNSEHER         2.000,00 A
  2 Stk x 1.000,00
SUMME   EUR       3.210,49
24.11.2026
`);
assert.deepStrictEqual(r.items.map((i) => [i.title, i.line_cents]), [['WASCHMASCHINE', 120050], ['KABEL', 999], ['FERNSEHER', 200000]]);
assert.strictEqual(r.items[2].price_cents, 100000);
assert.strictEqual(r.items[2].quantity, 2);
assert.strictEqual(r.total_cents, 321049);

// Mit Punkt als Dezimaltrenner wie bisher
const p = parseReceipt('LIDL\nMILCH 1.19 A\nSUMME 1.19');
assert.strictEqual(p.items[0].line_cents, 119);
assert.strictEqual(p.total_cents, 119);
console.log('✅ test_bon_tausender: OK');
