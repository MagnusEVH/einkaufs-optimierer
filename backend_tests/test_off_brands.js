// backend_tests/test_off_brands.js
// Prüft die Auswertung von scrapers/off_brands.js ohne Netz: Marken nur aus
// der typischen Kategorie der wortgenauen Treffer, Händlernamen raus,
// Schreibweise vereinheitlicht.

const assert = require('assert');
const { countBrands, tidyBrand, isRetailer, clean } = require('../scrapers/off_brands.js');

const P = (name, brands, cats) => ({ product_name: name, brands, categories_tags: cats });
const butter = ['en:dairies', 'en:fats', 'en:butters'];
const nut = ['en:spreads', 'en:nut-butters'];

// "Butter" findet auch Erdnussbutter: die zählt nicht
const products = [
  P('Irische Butter', 'Kerrygold', butter),
  P('Butter 250g', 'KERRYGOLD', butter),
  P('Süßrahmbutter', 'Meggle', butter),
  P('Butter mild gesalzen', 'Meggle, Meggle AG', butter),
  P('Butter', 'Edeka', butter),
  P('Butter', 'EDEKA', butter),
  P('Peanut Butter', 'Skippy', nut),
  P('Peanut Butter crunchy', 'Skippy', nut),
  P('Erdnussbutter', 'Jif', nut),
];
assert.deepStrictEqual(countBrands(products, ['butter']), ['Kerrygold', 'Meggle']);

// Zu wenige wortgenaue Treffer: lieber nichts
assert.deepStrictEqual(countBrands([P('Erdnussbutter', 'Jif', nut)], ['butter']), []);

assert.strictEqual(tidyBrand('LINDT'), 'Lindt');
assert.strictEqual(tidyBrand('ben & jerry\'s'), 'Ben & Jerry\'s');
assert.strictEqual(tidyBrand('dmBio'), 'dmBio');
assert.ok(isRetailer('REWE Bio') && isRetailer('Edeka') && isRetailer('Dm Bio'));
assert.ok(!isRetailer('Ja!') && !isRetailer('Realfood') && !isRetailer('Hitschler') && !isRetailer('dmBio'));

const cleaned = clean({ groups: { Milch: ['Edeka', 'Weihenstephan'], Brot: ['Rewe'] } });
assert.deepStrictEqual(cleaned.groups, { Milch: ['Weihenstephan'] });

console.log('✅ test_off_brands: Kategorie statt Suchrauschen, Händlernamen raus');
