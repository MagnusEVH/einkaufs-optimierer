// backend_tests/test_offene_preise_function.js
// Prüft die Edge Function supabase/functions/offene-preise ohne Deno und ohne Netz.

const assert = require('assert');
const fs = require('fs');
const path = require('path');
const { stripTypeScriptTypes } = require('node:module');
if (typeof stripTypeScriptTypes !== 'function') {
  console.error('test_offene_preise_function braucht Node >= 22.13 (stripTypeScriptTypes), läuft: ' + process.version);
  process.exit(1);
}

const SRC = path.join(__dirname, '..', 'supabase', 'functions', 'offene-preise', 'index.ts');
const NOW = new Date('2026-12-18T05:15:00Z');

function fakeDb({ recentRuns = 0, failDelete = false } = {}) {
  const ops = [];
  const from = (table) => {
    const op = { table, kind: null, filters: [], payload: null };
    ops.push(op);
    const result = () => {
      if (op.kind === 'select') return { count: recentRuns, data: null, error: null };
      if (op.kind === 'insert' && op.single) return { data: { id: 3 }, error: null };
      if (op.kind === 'delete' && failDelete) return { error: { message: 'nope' } };
      return { data: null, error: null };
    };
    const b = {
      select() { if (!op.kind) op.kind = 'select'; return b; },
      insert(p) { op.kind = 'insert'; op.payload = p; return b; },
      update(p) { op.kind = 'update'; op.payload = p; return b; },
      delete() { op.kind = 'delete'; return b; },
      eq(c, v) { op.filters.push(['eq', c, v]); return b; },
      gte(c, v) { op.filters.push(['gte', c, v]); return b; },
      single() { op.single = true; return b; },
      then(res, rej) { return Promise.resolve(result()).then(res, rej); },
    };
    return b;
  };
  return { from, ops };
}

async function load({ fetchImpl, db = fakeDb() }) {
  const calls = [];
  globalThis.Deno = { env: { get: (k) => ({ SUPABASE_URL: 'https://x.supabase.co', SUPABASE_SERVICE_ROLE_KEY: 'srv' }[k]) }, serve: () => {} };
  globalThis.__createClient = () => db;
  globalThis.fetch = async (url, init) => { calls.push({ url, init }); return fetchImpl(url, init); };
  let code = fs.readFileSync(SRC, 'utf8');
  code = code.replace(/import \{ createClient, type SupabaseClient \} from 'npm:@supabase\/supabase-js@2';/, 'const createClient = globalThis.__createClient;');
  const mod = await import('data:text/javascript;base64,' + Buffer.from(stripTypeScriptTypes(code) + `\n// ${Math.random()}`).toString('base64'));
  const call = async (body, method = 'POST') => {
    const res = await mod.handle(new Request('https://f/offene-preise', { method, headers: { 'Content-Type': 'application/json' }, body: method === 'POST' ? JSON.stringify(body) : undefined }), { now: NOW, pause: 0 });
    return { status: res.status, body: await res.json().catch(() => null) };
  };
  return { call, calls, db, mod };
}

const price = (id, extra = {}, loc = {}) => ({
  id,
  product_code: '4280001939547',
  price: 1.69,
  currency: 'EUR',
  price_is_discounted: false,
  date: '2026-12-17',
  product: { product_name: 'Skyr Natur', brands: 'Milbona', product_quantity: 500, product_quantity_unit: 'g' },
  location: { osm_brand: 'Lidl', osm_name: 'Lidl', osm_address_postcode: '55411', osm_address_country_code: 'DE', ...loc },
  ...extra,
});
const page = (items, pages = 1) => new Response(JSON.stringify({ items, total: items.length, page: 1, pages }), { status: 200 });

(async () => {
  let n = 0;
  const t = async (name, fn) => { await fn(); n++; console.log('  ok', name); };

  await t('Kette aus OSM-Marke', async () => {
    const { mod } = await load({ fetchImpl: () => page([]) });
    const cases = { 'ALDI Süd': 'aldi_sued', 'Aldi Nord': 'aldi_nord', Rewe: 'rewe', 'REWE City': 'rewe', EDEKA: 'edeka', 'Netto Marken-Discount': 'netto', dm: 'dm', 'dm-drogerie markt': 'dm', "denn's Biomarkt": 'bio', Rossmann: 'rossmann', 'Bäckerei Bubeck': null, Bayern: null, Admiral: null };
    for (const [b, c] of Object.entries(cases)) assert.strictEqual(mod.chainOf(b), c, b);
    assert.strictEqual(mod.chainOf(null, 'Kaufland Bingen'), 'kaufland');
  });

  await t('Zeile: Cent, Menge, nur EAN/EUR/DE/bekannte Kette/30 Tage', async () => {
    const { mod } = await load({ fetchImpl: () => page([]) });
    const since = '2026-11-18';
    assert.deepStrictEqual(mod.toRow(price(1), since), {
      id: 1, product_code: '4280001939547', product_name: 'Skyr Natur', brand: 'Milbona', quantity: '500 g', chain: 'lidl', postcode: '55411', price_cents: 169, discounted: false, observed_on: '2026-12-17',
    });
    assert.strictEqual(mod.toRow(price(2, { product_code: 'abc' }), since), null, 'ohne EAN');
    assert.strictEqual(mod.toRow(price(3, { currency: 'CHF' }), since), null, 'Währung');
    assert.strictEqual(mod.toRow(price(4, {}, { osm_address_country_code: 'AT' }), since), null, 'Land');
    assert.strictEqual(mod.toRow(price(5, {}, { osm_brand: 'Bäckerei Bubeck', osm_name: 'Bäckerei' }), since), null, 'Kette unbekannt');
    assert.strictEqual(mod.toRow(price(6, { date: '2026-10-01' }), since), null, 'zu alt');
    assert.strictEqual(mod.toRow(price(7, { price: 0 }), since), null, 'Preis 0');
    assert.strictEqual(mod.toRow(price(8, { date: null }), since), null, 'ohne Datum');
    assert.strictEqual(mod.toRow(price(9, { price_is_discounted: true }), since).discounted, true);
  });

  await t('Abruf: nur DE, 30 Tage, eigener User-Agent, blättert bis pages', async () => {
    let p = 0;
    const f = await load({ fetchImpl: () => (++p === 1 ? page([price(1), price(2)], 2) : page([price(3), price(1)], 2)) });
    const r = await f.call({ mode: 'sync' });
    assert.deepStrictEqual(r.body, { stored: 3, problem: null });
    assert.strictEqual(f.calls.length, 2);
    assert.ok(f.calls[0].url.includes('location__osm_address_country_code=DE&date__gte=2026-11-18&size=100&page=1'));
    assert.ok(f.calls[1].url.includes('page=2'));
    assert.match(f.calls[0].init.headers['User-Agent'], /^Einkaufsoptimierer\//);
  });

  await t('Ersetzen nach vollständigem Abruf, Lauf protokolliert', async () => {
    const db = fakeDb();
    const f = await load({ db, fetchImpl: () => page([price(1)]) });
    await f.call({ mode: 'sync' });
    const ops = db.ops.filter((o) => o.table === 'open_prices').map((o) => o.kind);
    assert.deepStrictEqual(ops, ['delete', 'insert']);
    assert.strictEqual(db.ops.find((o) => o.table === 'open_prices' && o.kind === 'insert').payload[0].fetched_at, NOW.toISOString());
    assert.deepStrictEqual(db.ops.find((o) => o.kind === 'update').payload, { stored: 1, note: null });
  });

  await t('HTTP-Fehler: alter Stand bleibt', async () => {
    const db = fakeDb();
    const f = await load({ db, fetchImpl: () => new Response('x', { status: 503 }) });
    const r = await f.call({ mode: 'sync' });
    assert.deepStrictEqual(r.body, { stored: 0, problem: 'HTTP 503' });
    assert.ok(!db.ops.some((o) => o.table === 'open_prices'));
  });

  await t('Löschen scheitert: nichts eingefügt', async () => {
    const db = fakeDb({ failDelete: true });
    const f = await load({ db, fetchImpl: () => page([price(1)]) });
    assert.deepStrictEqual((await f.call({ mode: 'sync' })).body, { stored: 0, problem: 'delete failed' });
    assert.ok(!db.ops.some((o) => o.table === 'open_prices' && o.kind === 'insert'));
  });

  await t('Drossel und Modus', async () => {
    const f = await load({ db: fakeDb({ recentRuns: 1 }), fetchImpl: () => page([]) });
    assert.deepStrictEqual((await f.call({ mode: 'sync' })).body, { skipped: true, reason: 'ran recently' });
    assert.strictEqual(f.calls.length, 0);
    assert.strictEqual((await f.call({ mode: 'x' })).status, 400);
    assert.strictEqual((await f.call(null, 'GET')).status, 405);
  });

  console.log(`test_offene_preise_function: ok (${n})`);
})().catch((e) => { console.error(e); process.exit(1); });
