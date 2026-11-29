// backend_tests/test_osm_stores.js
// Prüft den OSM-Export (scrapers/osm_stores.js) ohne Netz: Kettenerkennung,
// Landkreis, Region, Dubletten, Cluster, alte IDs. Und die eingecheckte Ladenliste.

const assert = require('assert');
const fs = require('fs');
const path = require('path');
const { classify, buildRows, buildAll, queryFor, REGIONS } = require('../scrapers/osm_stores');

let n = 0;
function t(name, fn) { fn(); n++; console.log('  ok', name); }

t('Ketten werden erkannt', () => {
  assert.strictEqual(classify({ shop: 'supermarket', name: 'Aldi Süd' }), 'aldi_sued');
  assert.strictEqual(classify({ shop: 'supermarket', name: 'ALDI', 'brand:wikidata': 'Q41171373' }), 'aldi_nord');
  assert.strictEqual(classify({ shop: 'supermarket', name: 'Aldi' }), 'aldi_sued');
  assert.strictEqual(classify({ shop: 'supermarket', brand: 'Netto Marken-Discount', name: 'Netto' }), 'netto');
  assert.strictEqual(classify({ shop: 'supermarket', name: 'Netto', 'brand:wikidata': 'Q552652' }), 'other');
  assert.strictEqual(classify({ shop: 'supermarket', name: 'E center' }), 'edeka');
  assert.strictEqual(classify({ shop: 'supermarket', name: 'REWE City' }), 'rewe');
  assert.strictEqual(classify({ shop: 'chemist', name: 'dm' }), 'dm');
  assert.strictEqual(classify({ shop: 'chemist', name: 'Müller' }), 'mueller');
  assert.strictEqual(classify({ shop: 'supermarket', name: "denn's Biomarkt" }), 'bio');
  assert.strictEqual(classify({ shop: 'convenience', name: 'Asia Markt Rahimi' }), 'asia');
  assert.strictEqual(classify({ shop: 'supermarket', name: 'Orient Market' }), 'international');
  assert.strictEqual(classify({ shop: 'supermarket', name: 'Wasgau' }), 'other');
  // Fehlklassifikationen aus der Prüfung 2026-11-29
  assert.strictEqual(classify({ shop: 'supermarket', name: 'Naturkreis' }), 'other');
  assert.strictEqual(classify({ shop: 'general', name: 'Kleiner Kinderbasar' }), null);
  assert.strictEqual(classify({ shop: 'supermarket', name: 'Baustelle Wohnen in Wittlich', organic: 'only' }), null);
  assert.strictEqual(classify({ shop: 'supermarket', name: 'Ihre Kette' }), null);
  assert.strictEqual(classify({ shop: 'deli', name: 'Alakus Ayfer', cuisine: 'turkish' }), 'international');
  assert.strictEqual(classify({ shop: 'convenience', name: 'Türkischer Supermarkt' }), 'international');
  // Kiosk ohne Asia/International-Bezug und Parfümerie fallen weg
  assert.strictEqual(classify({ shop: 'convenience', name: 'Kiosk am Markt' }), null);
  assert.strictEqual(classify({ shop: 'chemist', name: 'Parfümerie Pieper' }), null);
  // Polnische/russische Läden (Vorpommern, Grenze zu Polen)
  assert.strictEqual(classify({ shop: 'convenience', name: 'Polski Sklep' }), 'international');
  assert.strictEqual(classify({ shop: 'convenience', name: 'Sklep Smak' }), 'international');
  assert.strictEqual(classify({ shop: 'supermarket', name: 'Mixmarkt' }), 'international');
  assert.strictEqual(classify({ shop: 'convenience', name: 'Русский магазин' }), 'international');
  assert.strictEqual(classify({ shop: 'convenience', name: 'Asia Shop Hoa Mai', cuisine: 'vietnamese' }), 'asia');
  // Bioläden als Kleinladen (Usedom, Prüfung 2026-11-29)
  assert.strictEqual(classify({ shop: 'convenience', name: 'Bioladen grünfink', organic: 'yes' }), 'bio');
  assert.strictEqual(classify({ shop: 'convenience', name: 'Hofladen Sophien-Garten', organic: 'only' }), 'bio');
  assert.strictEqual(classify({ shop: 'health_food', name: 'Reformhaus Engel' }), 'bio');
});

t('ALDI je Region: ohne Angabe Süd in RLP, Nord in Vorpommern', () => {
  const rlp = REGIONS.find((r) => r.key === 'rlp'), vg = REGIONS.find((r) => r.key === 'vg');
  assert.strictEqual(classify({ shop: 'supermarket', name: 'ALDI' }, rlp.aldi), 'aldi_sued');
  assert.strictEqual(classify({ shop: 'supermarket', name: 'ALDI' }, vg.aldi), 'aldi_nord');
  // Eindeutige Angaben schlagen die Region
  assert.strictEqual(classify({ shop: 'supermarket', name: 'ALDI Süd' }, vg.aldi), 'aldi_sued');
  assert.strictEqual(classify({ shop: 'supermarket', name: 'ALDI', 'brand:wikidata': 'Q41171672' }, vg.aldi), 'aldi_sued');
  assert.strictEqual(classify({ shop: 'supermarket', name: 'ALDI', 'brand:wikidata': 'Q41171373' }, rlp.aldi), 'aldi_nord');
});

t('Abfrage je Region: RLP per Bundesland, Vorpommern-Greifswald per Regionalschlüssel', () => {
  assert.ok(/DE-RP/.test(queryFor(REGIONS[0])));
  const q = queryFor(REGIONS.find((r) => r.key === 'vg'));
  assert.ok(/"de:regionalschluessel"="13075"/.test(q));
  assert.ok(/sklep/.test(q) && /"supermarket"/.test(q) && /"chemist"/.test(q));
  assert.ok(/\["organic"="only"\]/.test(q) && /bioladen/.test(q), 'Bioläden als Kleinladen');
});

t('buildRows: Landkreis, Dublette, Cluster, alte ID', () => {
  const square = (name, lat0, lon0) => ({
    type: 'relation', id: 1, tags: { boundary: 'administrative', admin_level: '6', name },
    members: [{ type: 'way', role: 'outer', geometry: [
      { lat: lat0, lon: lon0 }, { lat: lat0, lon: lon0 + 1 }, { lat: lat0 + 1, lon: lon0 + 1 }, { lat: lat0 + 1, lon: lon0 }, { lat: lat0, lon: lon0 },
    ] }],
  });
  const els = [
    square('Landkreis Testkreis', 49, 7),
    { type: 'node', id: 1, lat: 49.5, lon: 7.5, tags: { shop: 'supermarket', name: 'Lidl' } },
    { type: 'way', id: 2, center: { lat: 49.5001, lon: 7.5001 }, tags: { shop: 'supermarket', name: 'Lidl', 'addr:street': 'A', 'addr:housenumber': '1' } },
    { type: 'node', id: 3, lat: 49.502, lon: 7.5, tags: { shop: 'supermarket', name: 'REWE' } },
    { type: 'node', id: 4, lat: 49.9, lon: 7.9, tags: { shop: 'supermarket', name: 'EDEKA' } },
    { type: 'node', id: 5, lat: 50.5, lon: 7.5, tags: { shop: 'supermarket', name: 'Penny' } },
  ];
  const legacy = [{ id: 'mb-test-rewe', chain: 'rewe', lat: 49.5025, lon: 7.5001 }, { id: 'mb-weg', chain: 'dm', lat: 49.1, lon: 7.1 }];
  const { rows, stats } = buildRows(els, legacy);
  assert.strictEqual(rows.length, 4, 'Lidl doppelt (Punkt + Gebäude) → einer');
  const byId = Object.fromEntries(rows.map((r) => [r[0], r]));
  assert.ok(byId['osm-w2'], 'Gebäude mit mehr Angaben bleibt');
  assert.strictEqual(byId['osm-w2'][3], 'A 1');
  assert.ok(byId['mb-test-rewe'], 'alte ID übernommen');
  assert.deepStrictEqual(stats.legacyIdsDropped, ['mb-weg']);
  assert.strictEqual(byId['osm-w2'][8], 'Testkreis');
  assert.strictEqual(byId['osm-n5'][8], '', 'außerhalb des Kreises');
  assert.ok(byId['osm-w2'][10] > 0 && byId['osm-w2'][10] === byId['mb-test-rewe'][10], 'Lidl + REWE < 500 m = Cluster');
  assert.strictEqual(byId['osm-n4'][10], 0);
});

t('buildAll: Region je Laden, ALDI Nord in Vorpommern', () => {
  const box = (name, lat0, lon0) => ({
    type: 'relation', id: 9, tags: { boundary: 'administrative', admin_level: '6', name },
    members: [{ type: 'way', role: 'outer', geometry: [
      { lat: lat0, lon: lon0 }, { lat: lat0, lon: lon0 + 1 }, { lat: lat0 + 1, lon: lon0 + 1 }, { lat: lat0 + 1, lon: lon0 }, { lat: lat0, lon: lon0 },
    ] }],
  });
  const { rows, stats } = buildAll({
    rlp: { elements: [box('Mainz-Bingen', 49.5, 7.5), { type: 'node', id: 10, lat: 49.9, lon: 7.9, tags: { shop: 'supermarket', name: 'ALDI' } }] },
    vg: { elements: [box('Vorpommern-Greifswald', 53.5, 13.3), { type: 'node', id: 11, lat: 54.09, lon: 13.38, tags: { shop: 'supermarket', name: 'ALDI' } }] },
  }, []);
  const byId = Object.fromEntries(rows.map((r) => [r[0], r]));
  const pick = (r) => [r[1], r[8], r[11]]; // Kette, Kreis, Region
  assert.deepStrictEqual(pick(byId['osm-n10']), ['aldi_sued', 'Mainz-Bingen', 'Rheinland-Pfalz']);
  assert.deepStrictEqual(pick(byId['osm-n11']), ['aldi_nord', 'Vorpommern-Greifswald', 'Mecklenburg-Vorpommern']);
  assert.deepStrictEqual(stats.byRegion, { 'Rheinland-Pfalz': 1, 'Mecklenburg-Vorpommern': 1 });
  assert.throws(() => buildAll({ rlp: { elements: [] } }, []), /vg/);
});

t('eingecheckte Ladenliste ist vollständig', () => {
  const data = JSON.parse(fs.readFileSync(path.join(__dirname, '..', 'app', 'assets', 'stores_osm.json'), 'utf8'));
  const iRegion = data.fields.indexOf('region'), iDistrict = data.fields.indexOf('district');
  assert.ok(iRegion > 0, 'Feld region');
  const rlp = data.rows.filter((r) => r[iRegion] === 'Rheinland-Pfalz');
  const vg = data.rows.filter((r) => r[iDistrict] === 'Vorpommern-Greifswald');
  assert.ok(rlp.length > 1500, 'RLP');
  assert.ok(vg.length > 80, 'Vorpommern-Greifswald');
  assert.ok(vg.every((r) => r[iRegion] === 'Mecklenburg-Vorpommern'));
  assert.ok(vg.some((r) => r[1] === 'asia'), 'Asia-Läden in Vorpommern-Greifswald');
  assert.ok(!vg.some((r) => r[1] === 'aldi_sued'), 'kein ALDI SÜD im Nordosten');
  assert.ok(data.rows.every((r) => r[iRegion]), 'jeder Laden hat eine Region');
  assert.ok(/OpenStreetMap/.test(data.source));
  const ids = new Set(data.rows.map((r) => r[0]));
  assert.strictEqual(ids.size, data.rows.length, 'IDs eindeutig');
  const chains = new Set(data.rows.map((r) => r[1]));
  for (const c of ['lidl', 'aldi_sued', 'rewe', 'netto', 'dm', 'rossmann', 'edeka', 'asia', 'international']) assert.ok(chains.has(c), c);
});

console.log(`test_osm_stores: ${n} ok`);
