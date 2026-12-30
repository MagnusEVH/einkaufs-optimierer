// backend_tests/test_offene_preise_dump.js
// Prüft tools/offene-preise (Dump → Tagesdatei → Branch) und tools/anstoss.mjs
// ohne Netz und ohne npm-Pakete.

const assert = require('assert');
const fs = require('fs');
const http = require('http');
const os = require('os');
const path = require('path');
const { execFile, execFileSync } = require('child_process');
const { pathToFileURL } = require('url');

const TOOLS = path.join(__dirname, '..', 'tools');
const TODAY = new Date('2026-12-27T06:00:00Z');

const row = (id, extra = {}) => ({
  id: BigInt(id), type: 'PRODUCT', product_code: '4280001939547', price: 1.69, price_is_discounted: false, price_per: null,
  currency: 'EUR', date: new Date('2026-12-20T00:00:00Z'), duplicate_of: null,
  location_osm_name: 'Lidl', location_osm_brand: 'Lidl', location_osm_address_country_code: 'DE',
  product_product_name: 'Skyr Natur', product_name: null, product_brands: 'Milbona', product_product_quantity: 500n, product_product_quantity_unit: 'g',
  owner: 'abc123', proof_id: 9, proof_file_path: 'x.webp', location_osm_address_postcode: '55411', ...extra,
});

(async () => {
  let n = 0;
  const t = async (name, fn) => { await fn(); n++; console.log('  ok', name); };
  const { chainOf } = await import(pathToFileURL(path.join(TOOLS, 'offene-preise', 'ketten.mjs')));
  const { compact, COLUMNS } = await import(pathToFileURL(path.join(TOOLS, 'offene-preise', 'kompakt.mjs')));

  await t('Kette aus OSM-Marke', () => {
    const cases = { 'ALDI Süd': 'aldi_sued', 'Aldi Nord': 'aldi_nord', Rewe: 'rewe', 'REWE City': 'rewe', EDEKA: 'edeka', 'Netto Marken-Discount': 'netto', dm: 'dm', 'dm-drogerie markt': 'dm', "denn's Biomarkt": 'bio', Rossmann: 'rossmann', 'Bäckerei Bubeck': null, Bayern: null, Admiral: null };
    for (const [b, c] of Object.entries(cases)) assert.strictEqual(chainOf(b), c, b);
    assert.strictEqual(chainOf(null, 'Kaufland Bingen'), 'kaufland');
  });

  await t('Netto: nur Marken-Discount zählt, die dänische Kette und Unklares nicht', () => {
    const yes = [['Netto Marken-Discount', 'Netto Marken-Discount'], ['Netto Marken-Discount', 'Netto'], ['Netto', 'Netto Marken-Discount'], [null, 'Netto Markendiscount'], [null, 'NETTO MARKEN DISCOUNT'], ['Netto City', null], [null, 'Netto City Marken-Discount']];
    const no = [['Netto', 'Netto'], ['Netto', null], [null, 'NETTO'], ['Netto', 'Netto Scottie'], ['Netto', 'Getränke Discount']];
    for (const [b, name] of yes) assert.strictEqual(chainOf(b, name), 'netto', `${b} / ${name}`);
    for (const [b, name] of no) assert.strictEqual(chainOf(b, name), null, `${b} / ${name}`);
    const basmati = { product_code: '5712876256195', product_product_name: 'Basmati Reis', product_brands: 'Rice Market', price: 2.69 };
    assert.strictEqual(compact([row(1, { ...basmati, location_osm_brand: 'Netto', location_osm_name: 'Netto' })], TODAY).prices.length, 0);
  });

  await t('Netto: Gegenprobe mit allen Läden der Karte', () => {
    const dir = path.join(__dirname, '..', 'app', 'assets', 'stores');
    const count = { danish: 0, discount: 0, unclear: 0 };
    for (const f of fs.readdirSync(dir).filter((x) => x !== 'index.json')) {
      for (const [id, chain, name] of JSON.parse(fs.readFileSync(path.join(dir, f), 'utf8')).rows) {
        if (!/\bnetto\b/i.test(name)) continue;
        const got = chainOf(null, name);
        if (chain !== 'netto') { assert.strictEqual(got, null, `${id} ${name}`); count.danish++; }
        else if (got === 'netto') count.discount++;
        else count.unclear++;
      }
    }
    assert.ok(count.danish > 200, JSON.stringify(count));
    assert.ok(count.unclear < count.discount * 0.02, `kaum Marken-Discount verloren: ${JSON.stringify(count)}`);
  });

  await t('Tagesdatei: Format, feste Reihenfolge, nichts Persönliches', () => {
    const rows = [row(2, { price: 0.29, location_osm_brand: 'ALDI Süd', price_is_discounted: true }), row(1), row(3, { product_code: '0011210002173', product_product_name: 'Möhren\u0000 ', product_brands: null, product_product_quantity: null })];
    const out = compact(rows, TODAY);
    assert.deepStrictEqual(out, {
      format: 1, source: 'Open Prices / Open Food Facts', license: 'ODbL-1.0', days: 180,
      chains: ['aldi_sued', 'lidl'],
      products: [['0011210002173', 'Möhren', null, null], ['4280001939547', 'Skyr Natur', 'Milbona', '500 g']],
      prices: [[1, 1, 1, 169, 0, '2026-12-20'], [2, 1, 0, 29, 1, '2026-12-20'], [3, 0, 1, 169, 0, '2026-12-20']],
    });
    assert.strictEqual(JSON.stringify(compact([...rows].reverse(), TODAY)), JSON.stringify(out));
    assert.ok(!COLUMNS.some((c) => /owner|proof|postcode|created|source/.test(c)), 'keine Spalten zu Personen oder Belegen');
  });

  await t('Aussortiert: Land, Währung, Kette, EAN, Alter, Zukunft, Doppelte, Kilopreis, ohne Namen', () => {
    const bad = [
      { location_osm_address_country_code: 'AT' }, { currency: 'CHF' }, { location_osm_brand: null, location_osm_name: 'Bayern' },
      { product_code: null }, { product_code: '123' }, { date: null }, { date: new Date('2026-06-29T00:00:00Z') }, { date: new Date('2026-12-28T00:00:00Z') },
      { duplicate_of: 7n }, { price_per: 'KILOGRAM' }, { product_product_name: null }, { price: 0 }, { price: null }, { price: 1001 },
    ];
    for (const b of bad) assert.strictEqual(compact([row(1, b)], TODAY).prices.length, 0, Object.keys(b)[0]);
    assert.strictEqual(compact([row(1, { date: new Date('2026-06-30T00:00:00Z') })], TODAY).prices.length, 1, 'genau 180 Tage');
  });

  await t('Veröffentlichen: ein Commit, wird ersetzt, gleicher Inhalt ohne Push', () => {
    const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'preisdaten-'));
    const remote = path.join(tmp, 'remote.git');
    const out = path.join(tmp, 'out');
    fs.mkdirSync(out);
    execFileSync('git', ['init', '-q', '--bare', remote]);
    const publish = (text) => {
      fs.writeFileSync(path.join(out, 'offene-preise.json'), text);
      return execFileSync('node', [path.join(TOOLS, 'offene-preise', 'veroeffentlichen.mjs'), out], { env: { ...process.env, REMOTE: remote }, encoding: 'utf8' }).trim();
    };
    const git = (...a) => execFileSync('git', ['--git-dir', remote, ...a], { encoding: 'utf8' }).trim();
    assert.strictEqual(publish('{"a":1}'), 'Veröffentlicht');
    const first = git('rev-parse', 'preisdaten');
    assert.strictEqual(publish('{"a":1}'), 'Unverändert, kein Push');
    assert.strictEqual(git('rev-parse', 'preisdaten'), first);
    assert.strictEqual(publish('{"a":2}'), 'Veröffentlicht');
    assert.strictEqual(git('rev-list', '--count', 'preisdaten'), '1');
    assert.strictEqual(git('show', 'preisdaten:offene-preise.json'), '{"a":2}');
    fs.rmSync(tmp, { recursive: true, force: true });
  });

  await t('Anstoß: rot bei gemeldetem Problem, grün bei skipped', async () => {
    let reply;
    const server = http.createServer((req, res) => { res.writeHead(reply[0]); res.end(reply[1]); });
    await new Promise((ok) => server.listen(0, '127.0.0.1', ok));
    const URL = `http://127.0.0.1:${server.address().port}`;
    const code = (status, body) => new Promise((ok) => {
      reply = [status, typeof body === 'string' ? body : JSON.stringify(body)];
      execFile('node', [path.join(TOOLS, 'anstoss.mjs'), 'x', 'sync'], { env: { ...process.env, URL, KEY: 'k' } }, (e) => ok(e ? e.code : 0));
    });
    assert.strictEqual(await code(200, { stored: 5, problem: null }), 0);
    assert.strictEqual(await code(200, { counts: {}, problems: [], remaining: ['penny'] }), 0);
    assert.strictEqual(await code(200, { skipped: true, reason: 'ran recently' }), 0);
    assert.strictEqual(await code(200, { stored: 0, problem: 'file: HTTP 404' }), 1);
    assert.strictEqual(await code(200, { counts: {}, problems: ['penny: HTTP 500'] }), 1);
    assert.strictEqual(await code(502, { error: 'x' }), 1);
    assert.strictEqual(await code(200, '<html>'), 1);
    server.close();
  });

  await t('Workflow: jeder Schritt unabhängig, Schreibrecht nur für die Tagesdatei', () => {
    const yml = fs.readFileSync(path.join(__dirname, '..', '.github', 'workflows', 'angebotsmelder.yml'), 'utf8');
    assert.strictEqual(yml.match(/cron:/g).length, 3);
    assert.strictEqual(yml.match(/if: \$\{\{ !cancelled\(\) \}\}\r?\n\s+run: node tools\/anstoss\.mjs/g).length, 3);
    assert.strictEqual(yml.match(/contents: write/g).length, 1);
    assert.match(yml, /^permissions: \{\}/m);
  });

  console.log(`test_offene_preise_dump: ok (${n})`);
})().catch((e) => { console.error(e); process.exit(1); });
