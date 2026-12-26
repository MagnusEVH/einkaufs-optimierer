// backend_tests/test_osm_stores.js
// Prüft den OSM-Export (scrapers/osm_stores.js) ohne Netz: Kettenerkennung,
// ALDI Nord/Süd, Ladengröße, Dubletten, Cluster, alte IDs, Kacheln. Und die
// eingecheckten Kacheln in app/assets/stores/ (ganz Deutschland).

const assert = require('assert');
const fs = require('fs');
const os = require('os');
const path = require('path');
const {
  classify, sizeOf, boxArea, buildRows, buildAll, resolveAldi, queryFor, tileKey, splitTiles, writeTiles,
  REGIONS, FIELDS, ALDI_UNKNOWN,
} = require('../scrapers/osm_stores');

let n = 0;
function t(name, fn) { fn(); n++; console.log('  ok', name); }
const region = (key) => REGIONS.find((r) => r.key === key);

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
  assert.strictEqual(classify({ shop: 'supermarket', name: 'Naturkreis' }), 'other');
  assert.strictEqual(classify({ shop: 'general', name: 'Kleiner Kinderbasar' }), null);
  assert.strictEqual(classify({ shop: 'supermarket', name: 'Baustelle Wohnen in Wittlich', organic: 'only' }), null);
  assert.strictEqual(classify({ shop: 'supermarket', name: 'Ihre Kette' }), null);
  assert.strictEqual(classify({ shop: 'deli', name: 'Alakus Ayfer', cuisine: 'turkish' }), 'international');
  assert.strictEqual(classify({ shop: 'convenience', name: 'Türkischer Supermarkt' }), 'international');
  assert.strictEqual(classify({ shop: 'convenience', name: 'Kiosk am Markt' }), null);
  assert.strictEqual(classify({ shop: 'chemist', name: 'Parfümerie Pieper' }), null);
  assert.strictEqual(classify({ shop: 'convenience', name: 'Polski Sklep' }), 'international');
  assert.strictEqual(classify({ shop: 'supermarket', name: 'Mixmarkt' }), 'international');
  assert.strictEqual(classify({ shop: 'convenience', name: 'Русский магазин' }), 'international');
  assert.strictEqual(classify({ shop: 'convenience', name: 'Asia Shop Hoa Mai', cuisine: 'vietnamese' }), 'asia');
  assert.strictEqual(classify({ shop: 'convenience', name: 'Bioladen grünfink', organic: 'yes' }), 'bio');
  assert.strictEqual(classify({ shop: 'health_food', name: 'Reformhaus Engel' }), 'bio');
});

t('ALDI je Bundesland: Süd in RLP, Nord in MV, offen in NRW und Hessen', () => {
  assert.strictEqual(REGIONS.length, 16);
  assert.strictEqual(classify({ shop: 'supermarket', name: 'ALDI' }, region('DE-RP').aldi), 'aldi_sued');
  assert.strictEqual(classify({ shop: 'supermarket', name: 'ALDI' }, region('DE-MV').aldi), 'aldi_nord');
  assert.strictEqual(classify({ shop: 'supermarket', name: 'ALDI' }, region('DE-NW').aldi), ALDI_UNKNOWN);
  assert.strictEqual(classify({ shop: 'supermarket', name: 'ALDI Süd' }, region('DE-MV').aldi), 'aldi_sued');
  assert.strictEqual(classify({ shop: 'supermarket', name: 'ALDI', 'brand:wikidata': 'Q41171373' }, region('DE-RP').aldi), 'aldi_nord');
});

t('ALDI ohne Angabe: Mehrheit der nächsten Nachbarn', () => {
  const stats = { aldiByNeighbours: 0 };
  const s = (chain, lat, lon) => ({ chain, lat, lon });
  const stores = [s('aldi_nord', 51.5, 7.0), s('aldi_nord', 51.6, 7.1), s('aldi_sued', 50.9, 6.9), s(ALDI_UNKNOWN, 51.55, 7.05)];
  resolveAldi(stores, stats);
  assert.strictEqual(stores[3].chain, 'aldi_nord');
  assert.strictEqual(stats.aldiByNeighbours, 1);
});

t('Abfrage je Bundesland per ISO-Code, Gebäude mit Umrissbox', () => {
  const q = queryFor(region('DE-BY'));
  assert.ok(/"ISO3166-2"="DE-BY"/.test(q));
  assert.ok(/sklep/.test(q) && /"supermarket"/.test(q) && /"chemist"/.test(q));
  assert.ok(/\["organic"="only"\]/.test(q) && /bioladen/.test(q), 'Bioläden als Kleinladen');
  assert.ok(/out tags bb/.test(q));
});

t('Ladengröße: Format, Kette, Ladentyp, Gebäudeumriss, sonst unbekannt', () => {
  assert.strictEqual(sizeOf({ shop: 'supermarket', name: 'Kaufland' }, 'kaufland', null), 'L');
  assert.strictEqual(sizeOf({ shop: 'supermarket', name: 'E center' }, 'edeka', null), 'L');
  assert.strictEqual(sizeOf({ shop: 'supermarket', name: 'nahkauf' }, 'rewe', null), 'S');
  assert.strictEqual(sizeOf({ shop: 'supermarket', name: 'REWE To Go' }, 'rewe', null), 'S');
  assert.strictEqual(sizeOf({ shop: 'convenience', name: 'Asia Shop' }, 'asia', null), 'S');
  assert.strictEqual(sizeOf({ shop: 'supermarket', name: 'Lidl', building: 'yes' }, 'lidl', 3600), 'M');
  assert.strictEqual(sizeOf({ shop: 'supermarket', name: 'Hit', building: 'retail' }, 'other', 9000), 'L');
  assert.strictEqual(sizeOf({ shop: 'supermarket', name: 'Dorfmarkt', building: 'yes' }, 'other', 400), 'S');
  assert.strictEqual(sizeOf({ shop: 'supermarket', name: 'Lidl' }, 'lidl', null), '', 'Punkt ohne Umriss: unbekannt');
  assert.strictEqual(sizeOf({ shop: 'supermarket', name: 'REWE' }, 'rewe', 9000), '', 'Fläche ohne Gebäude (z. B. mit Parkplatz): unbekannt');
  const a = boxArea({ minlat: 49.9476497, minlon: 7.9024406, maxlat: 49.948117, maxlon: 7.9034125 });
  assert.ok(a > 3000 && a < 4000, `Lidl Bingen ~3.600 m² Box, war ${a}`);
});

t('buildRows: Dublette, Cluster, alte ID, Größe, Region', () => {
  const els = [
    { type: 'node', id: 1, lat: 49.5, lon: 7.5, tags: { shop: 'supermarket', name: 'Lidl' } },
    { type: 'way', id: 2, bounds: { minlat: 49.50005, minlon: 7.50005, maxlat: 49.50045, maxlon: 7.50075 },
      tags: { shop: 'supermarket', name: 'Lidl', building: 'yes', 'addr:street': 'A', 'addr:housenumber': '1' } },
    { type: 'node', id: 3, lat: 49.502, lon: 7.5, tags: { shop: 'supermarket', name: 'REWE' } },
    { type: 'node', id: 4, lat: 49.9, lon: 7.9, tags: { shop: 'supermarket', name: 'EDEKA' } },
    { type: 'node', id: 5, lat: 50.5, lon: 7.5, tags: { shop: 'supermarket', name: 'Kaufland' } },
  ];
  const legacy = [{ id: 'mb-test-rewe', chain: 'rewe', lat: 49.5025, lon: 7.5001 }, { id: 'mb-weg', chain: 'dm', lat: 49.1, lon: 7.1 }];
  const { rows, stats } = buildRows(els, legacy);
  const col = (r, f) => r[FIELDS.indexOf(f)];
  assert.strictEqual(rows.length, 4, 'Lidl doppelt (Punkt + Gebäude) → einer');
  const byId = Object.fromEntries(rows.map((r) => [r[0], r]));
  assert.ok(byId['osm-w2'], 'Gebäude mit mehr Angaben bleibt');
  assert.strictEqual(col(byId['osm-w2'], 'address'), 'A 1');
  assert.ok(Math.abs(col(byId['osm-w2'], 'lat') - 49.50025) < 1e-5, 'Mitte der Umrissbox');
  assert.strictEqual(col(byId['osm-w2'], 'size'), 'M');
  assert.strictEqual(col(byId['osm-n5'], 'size'), 'L');
  assert.strictEqual(col(byId['osm-n4'], 'size'), '');
  assert.strictEqual(col(byId['osm-n4'], 'region'), 'Rheinland-Pfalz');
  assert.ok(byId['mb-test-rewe'], 'alte ID übernommen');
  assert.deepStrictEqual(stats.legacyIdsDropped, ['mb-weg']);
  assert.ok(col(byId['osm-w2'], 'cluster') > 0 && col(byId['osm-w2'], 'cluster') === col(byId['mb-test-rewe'], 'cluster'), 'Lidl + REWE < 500 m = Cluster');
  assert.strictEqual(col(byId['osm-n4'], 'cluster'), 0);
});

t('buildAll: Bundesland je Laden; fehlende Antwort ist ein Fehler', () => {
  const { rows, stats } = buildAll({
    'DE-RP': { elements: [{ type: 'node', id: 10, lat: 49.9, lon: 7.9, tags: { shop: 'supermarket', name: 'ALDI' } }] },
    'DE-MV': { elements: [{ type: 'node', id: 11, lat: 54.09, lon: 13.38, tags: { shop: 'supermarket', name: 'ALDI' } }] },
  }, [], { partial: true });
  const byId = Object.fromEntries(rows.map((r) => [r[0], r]));
  assert.strictEqual(byId['osm-n10'][1], 'aldi_sued');
  assert.strictEqual(byId['osm-n11'][1], 'aldi_nord');
  assert.deepStrictEqual(stats.byRegion, { 'Rheinland-Pfalz': 1, 'Mecklenburg-Vorpommern': 1 });
  assert.throws(() => buildAll({ 'DE-RP': { elements: [] } }, []), /DE-SH/);
});

t('Kacheln: Schlüssel wie in der App, Index mit Anzahl', () => {
  assert.strictEqual(tileKey(49.965, 7.9), '99_15');
  assert.strictEqual(tileKey(52.52, 13.405), '105_26');
  const row = (id, lat, lon) => [id, 'rewe', 'REWE', '', lat, lon, '', '', '', 0, 'X', ''];
  const tiles = splitTiles([row('a', 49.96, 7.9), row('b', 49.97, 7.95), row('c', 52.5, 13.4)]);
  assert.deepStrictEqual(Object.keys(tiles).sort(), ['105_26', '99_15']);
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'tiles-'));
  const index = writeTiles([row('a', 49.96, 7.9), row('c', 52.5, 13.4)], '2026-12-25', dir);
  assert.deepStrictEqual(index.tiles, { '99_15': 1, '105_26': 1 });
  assert.ok(fs.existsSync(path.join(dir, 'index.json')) && fs.existsSync(path.join(dir, '99_15.json')));
  fs.rmSync(dir, { recursive: true, force: true });
});

t('eingecheckte Kacheln: ganz Deutschland, vollständig', () => {
  const dir = path.join(__dirname, '..', 'app', 'assets', 'stores');
  const index = JSON.parse(fs.readFileSync(path.join(dir, 'index.json'), 'utf8'));
  assert.ok(/OpenStreetMap/.test(index.source));
  assert.strictEqual(index.tileDeg, 0.5);
  assert.deepStrictEqual(index.fields, FIELDS);
  assert.strictEqual(index.regions.length, 16);
  const rows = [];
  for (const [key, count] of Object.entries(index.tiles)) {
    const tile = JSON.parse(fs.readFileSync(path.join(dir, `${key}.json`), 'utf8'));
    assert.strictEqual(tile.rows.length, count, key);
    for (const r of tile.rows) assert.strictEqual(tileKey(r[4], r[5]), key, `${r[0]} liegt in ${key}`);
    rows.push(...tile.rows);
  }
  assert.ok(rows.length > 35000, `ganz Deutschland, war ${rows.length}`);
  const col = (f) => FIELDS.indexOf(f);
  assert.strictEqual(new Set(rows.map((r) => r[0])).size, rows.length, 'IDs eindeutig');
  assert.ok(rows.every((r) => r[col('region')]), 'jeder Laden hat ein Bundesland');
  assert.ok(rows.every((r) => ['S', 'M', 'L', ''].includes(r[col('size')])));
  assert.ok(!rows.some((r) => r[1] === ALDI_UNKNOWN), 'jede ALDI-Filiale zugeordnet');
  const inRegion = (name) => rows.filter((r) => r[col('region')] === name);
  assert.ok(!inRegion('Mecklenburg-Vorpommern').some((r) => r[1] === 'aldi_sued'), 'kein ALDI SÜD im Nordosten');
  assert.ok(!inRegion('Bayern').some((r) => r[1] === 'aldi_nord'), 'kein ALDI Nord in Bayern');
  const chains = new Set(rows.map((r) => r[1]));
  for (const c of ['lidl', 'aldi_sued', 'aldi_nord', 'rewe', 'netto', 'dm', 'rossmann', 'edeka', 'kaufland', 'asia', 'international']) {
    assert.ok(chains.has(c), c);
  }
  for (const id of ['mb-bingen-aldi', 'mb-bingen-lidl', 'mb-bingen-rewe', 'mb-bingen-dm']) {
    assert.ok(rows.some((r) => r[0] === id), id);
  }
  // Größte Kachel klein genug für das Handy (Berlin ~ 200 KB)
  const biggest = Math.max(...Object.keys(index.tiles).map((k) => fs.statSync(path.join(dir, `${k}.json`)).size));
  assert.ok(biggest < 400000, `größte Kachel ${biggest} B`);
});

console.log(`test_osm_stores: ${n} ok`);
