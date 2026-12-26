// backend_tests/test_kettenangebote_function.js
// Prüft die Edge Function supabase/functions/kettenangebote ohne Deno und ohne Netz:
// TypeScript-Typen werden mit Node entfernt, Deno/Supabase/fetch sind Attrappen.

const assert = require('assert');
const fs = require('fs');
const path = require('path');
const { stripTypeScriptTypes } = require('node:module');
if (typeof stripTypeScriptTypes !== 'function') {
  console.error('test_kettenangebote_function braucht Node >= 22.13 (stripTypeScriptTypes), läuft: ' + process.version);
  process.exit(1);
}

const SRC = path.join(__dirname, '..', 'supabase', 'functions', 'kettenangebote', 'index.ts');
const NOW = new Date('2026-12-18T05:15:00Z');

// Attrappe für den Supabase-Client: zeichnet jede Abfrage auf.
// runs = Läufe der letzten 20 h; raced = Lauf, der zwischen Prüfen und Eintragen dazukam.
function fakeDb({ runs = [], raced = null, failUpsert = false, failLog = false } = {}) {
  const ops = [];
  let selects = 0;
  const from = (table) => {
    const op = { table, kind: null, filters: [], payload: null };
    ops.push(op);
    const result = () => {
      if (op.kind === 'select') return failLog ? { data: null, error: { message: 'x' } } : { data: selects++ && raced ? [...runs, raced] : runs, error: null };
      if (op.kind === 'insert' && op.single) return { data: { id: 7 }, error: null };
      if (op.kind === 'upsert' && failUpsert) return { error: { message: 'nope' } };
      return { data: null, error: null };
    };
    const b = {
      select(_c, _o) { if (!op.kind) op.kind = 'select'; return b; },
      insert(p) { op.kind = 'insert'; op.payload = p; return b; },
      upsert(p, o) { op.kind = 'upsert'; op.payload = p; op.options = o; return b; },
      update(p) { op.kind = 'update'; op.payload = p; return b; },
      delete() { op.kind = 'delete'; return b; },
      eq(c, v) { op.filters.push(['eq', c, v]); return b; },
      gte(c, v) { op.filters.push(['gte', c, v]); return b; },
      lt(c, v) { op.filters.push(['lt', c, v]); return b; },
      single() { op.single = true; return b; },
      then(res, rej) { return Promise.resolve(result()).then(res, rej); },
    };
    return b;
  };
  return { from, ops };
}

async function load({ apiKey = null, fetchImpl, db = fakeDb() }) {
  const calls = [];
  globalThis.Deno = {
    env: { get: (k) => ({ PRIJSPROFEET_API_KEY: apiKey, SUPABASE_URL: 'https://x.supabase.co', SUPABASE_SERVICE_ROLE_KEY: 'srv' }[k]) },
    serve: () => {},
  };
  globalThis.__createClient = () => db;
  globalThis.fetch = async (url, init) => { calls.push({ url, init }); return fetchImpl(url, init); };
  let code = fs.readFileSync(SRC, 'utf8');
  code = code.replace(/import \{ createClient, type SupabaseClient \} from 'npm:@supabase\/supabase-js@2';/, 'const createClient = globalThis.__createClient;');
  const js = stripTypeScriptTypes(code);
  const mod = await import('data:text/javascript;base64,' + Buffer.from(js + `\n// ${Math.random()}`).toString('base64'));
  const call = async (body, method = 'POST') => {
    const res = await mod.handle(new Request('https://f/kettenangebote', {
      method,
      headers: { 'Content-Type': 'application/json' },
      body: method === 'POST' ? JSON.stringify(body) : undefined,
    }), { now: NOW, pause: 0 });
    return { status: res.status, body: await res.json().catch(() => null) };
  };
  return { call, calls, db, mod };
}

const product = (n, extra = {}) => ({
  product_id: `aldi_sued_${n}_2026-12-21`,
  name: `Produkt ${n}`,
  brand: 'Marke',
  quantity: '400 g',
  price: 3.99,
  original_price: 4.49,
  unit_price: 9.98,
  unit: 'kg',
  unified_category: 'diepvries',
  valid_from: '2026-12-21',
  valid_until: '2026-12-27',
  product_url: 'https://www.aldi-sued.de/produkt/x',
  image_url: 'https://dm.emea.cms.aldi.cx/x.jpg',
  is_promotional: true,
  ...extra,
});
const page = (products, total) => new Response(JSON.stringify({ total, page: 1, page_size: 100, products }), { status: 200 });

(async () => {
  let n = 0;
  const t = async (name, fn) => { await fn(); n++; console.log('  ok', name); };

  await t('ohne Key: nur ALDI Süd, ohne X-API-Key, eigener User-Agent', async () => {
    const f = await load({ fetchImpl: () => page([product(1), product(2)], 2) });
    const r = await f.call({ mode: 'sync' });
    assert.strictEqual(r.status, 200);
    assert.deepStrictEqual(r.body.counts, { aldi_sued: 2 });
    assert.strictEqual(r.body.keyed, false);
    assert.strictEqual(f.calls.length, 1);
    assert.ok(f.calls[0].url.startsWith('https://www.prijsprofeet.de/api/v1/products?retailer=aldi_sued&page=1'));
    assert.strictEqual(f.calls[0].init.headers['X-API-Key'], undefined);
    assert.match(f.calls[0].init.headers['User-Agent'], /^Einkaufsoptimierer\//);
  });

  await t('mit Key: fünf Ketten, Key nur im Header, nie in der URL', async () => {
    const f = await load({ apiKey: 'SECRET-KEY', fetchImpl: () => page([product(1)], 1) });
    const r = await f.call({ mode: 'sync' });
    assert.deepStrictEqual(Object.keys(r.body.counts).sort(), ['aldi_nord', 'aldi_sued', 'denns', 'netto_de', 'penny']);
    for (const c of f.calls) {
      assert.strictEqual(c.init.headers['X-API-Key'], 'SECRET-KEY');
      assert.ok(!c.url.includes('SECRET-KEY'));
    }
    assert.ok(!JSON.stringify(r.body).includes('SECRET-KEY'), 'Key nicht in der Antwort');
  });

  const run = (id, minutesAgo, note, counts = {}) => ({ id, at: new Date(NOW - minutesAgo * 60_000).toISOString(), note, counts });

  await t('Drossel: nur Erfolg sperrt 20 h, Fehler 30 min, höchstens 3 Fehlversuche', async () => {
    const reason = async (runs, raced) => {
      const f = await load({ db: fakeDb({ runs, raced }), fetchImpl: () => page([product(1)], 1) });
      const r = await f.call({ mode: 'sync' });
      if (r.body.skipped) assert.strictEqual(f.calls.length, 0);
      return r.body.skipped ? r.body.reason : 'lief';
    };
    assert.strictEqual(await reason([run(1, 600, null)]), 'ran recently');
    assert.strictEqual(await reason([run(1, 29, 'aldi_sued: HTTP 500')]), 'retry later');
    assert.strictEqual(await reason([run(1, 31, 'aldi_sued: HTTP 500')]), 'lief');
    assert.strictEqual(await reason([run(1, 31, 'running')]), 'lief', 'abgebrochener Lauf sperrt nicht 20 h');
    assert.strictEqual(await reason([run(1, 300, 'x'), run(2, 200, 'running'), run(3, 100, 'x')]), 'too many failures');
    assert.strictEqual(await reason([1, 2, 3, 4, 5].map((i) => run(i, 100 * i, 'weiter: penny'))), 'lief');
    assert.strictEqual(await reason([1, 2, 3, 4, 5, 6].map((i) => run(i, 100 * i, 'weiter: penny'))), 'too many runs');
    assert.strictEqual(await reason([], run(6, 0, 'running')), 'retry later', 'gleichzeitiger Anstoß');
    assert.strictEqual(await reason([], run(8, 0, 'running')), 'lief', 'der spätere der beiden weicht');
  });

  await t('Protokoll nicht lesbar: kein Abruf (sonst ohne Drossel)', async () => {
    const f = await load({ db: fakeDb({ failLog: true }), fetchImpl: () => page([], 0) });
    assert.strictEqual((await f.call({ mode: 'sync' })).status, 500);
    assert.strictEqual(f.calls.length, 0);
  });

  await t('Wiederholung holt nur die fehlenden Ketten', async () => {
    const f = await load({ apiKey: 'K', db: fakeDb({ runs: [run(1, 90, 'penny: HTTP 500', { aldi_sued: 5, aldi_nord: 3, netto_de: 0 })] }), fetchImpl: () => page([product(1)], 1) });
    const r = await f.call({ mode: 'sync' });
    assert.deepStrictEqual(Object.keys(r.body.counts), ['penny', 'denns']);
    assert.strictEqual(f.calls.length, 2);
  });

  await t('Zeitbudget: Rest beim nächsten Lauf, ohne Fehler', async () => {
    const db = fakeDb();
    const real = Date.now;
    let clock = 0;
    const f = await load({ apiKey: 'K', db, fetchImpl: () => { clock += 40_000; return page([product(1)], 1); } });
    Date.now = () => clock;
    let r;
    try { r = await f.call({ mode: 'sync' }); } finally { Date.now = real; }
    assert.deepStrictEqual(r.body.remaining, ['penny', 'netto_de', 'denns']);
    assert.deepStrictEqual(r.body.problems, []);
    assert.strictEqual(db.ops.find((o) => o.kind === 'update').payload.note, 'weiter: penny, netto_de, denns');
  });

  await t('Blättern bis total erreicht, Doppelte nur einmal', async () => {
    const full = Array.from({ length: 100 }, (_, i) => product(i));
    let p = 0;
    const f = await load({ fetchImpl: () => (++p === 1 ? page(full, 130) : page([product(5), ...Array.from({ length: 29 }, (_, i) => product(200 + i))], 130)) });
    const r = await f.call({ mode: 'sync' });
    assert.strictEqual(f.calls.length, 2);
    assert.ok(f.calls[1].url.includes('page=2'));
    assert.strictEqual(r.body.counts.aldi_sued, 129, 'product(5) doppelt');
  });

  await t('Zeilen: Cent, Datum, abgelaufene und Nicht-Angebote raus, nur https-Links', async () => {
    const f = await load({ fetchImpl: () => page([], 0) });
    const row = f.mod.toRow(product(1, { product_url: 'javascript:alert(1)' }), 'aldi_sued', '2026-12-18');
    assert.strictEqual(row.price_cents, 399);
    assert.strictEqual(row.original_price_cents, 449);
    assert.strictEqual(row.unit_price_cents, 998);
    assert.strictEqual(row.product_url, null);
    assert.strictEqual(row.valid_until, '2026-12-27');
    assert.strictEqual(f.mod.toRow(product(2, { valid_until: '2026-12-17' }), 'aldi_sued', '2026-12-18'), null, 'abgelaufen');
    assert.strictEqual(f.mod.toRow(product(3, { is_promotional: false }), 'aldi_sued', '2026-12-18'), null, 'kein Angebot');
    assert.strictEqual(f.mod.toRow(product(4, { name: '' }), 'aldi_sued', '2026-12-18'), null, 'ohne Namen');
    assert.strictEqual(f.mod.toRow(product(5, { price: -1 }), 'aldi_sued', '2026-12-18').price_cents, null, 'negativer Preis');
  });

  await t('Aufräumen älter als 24 h, je Kette erst schreiben, dann Veraltetes löschen, Lauf protokolliert', async () => {
    const db = fakeDb();
    const f = await load({ db, fetchImpl: () => page([product(1)], 1) });
    await f.call({ mode: 'sync' });
    const offers = db.ops.filter((o) => o.table === 'chain_offers');
    assert.deepStrictEqual(offers.map((o) => o.kind), ['delete', 'upsert', 'delete']);
    assert.deepStrictEqual(offers[0].filters, [['lt', 'fetched_at', '2026-12-17T05:15:00.000Z']]);
    assert.strictEqual(offers[1].payload[0].fetched_at, NOW.toISOString());
    assert.deepStrictEqual(offers[1].options, { onConflict: 'id' });
    assert.deepStrictEqual(offers[2].filters, [['eq', 'retailer', 'aldi_sued'], ['lt', 'fetched_at', NOW.toISOString()]]);
    const upd = db.ops.find((o) => o.table === 'chain_offer_runs' && o.kind === 'update');
    assert.deepStrictEqual(upd.payload, { counts: { aldi_sued: 1 }, note: null });
  });

  await t('HTTP-Fehler: alte Zeilen bleiben (kein Löschen), Fehler im Protokoll', async () => {
    const db = fakeDb();
    const f = await load({ db, fetchImpl: () => new Response('nope', { status: 429 }) });
    const r = await f.call({ mode: 'sync' });
    assert.strictEqual(r.status, 200);
    assert.deepStrictEqual(r.body.problems, ['aldi_sued: HTTP 429']);
    const offers = db.ops.filter((o) => o.table === 'chain_offers');
    assert.deepStrictEqual(offers.map((o) => o.kind), ['delete'], 'nur das 24-h-Aufräumen');
    assert.deepStrictEqual(offers[0].filters[0][0], 'lt');
  });

  await t('Schreiben scheitert: alter Stand bleibt, Fehler gemeldet', async () => {
    const db = fakeDb({ failUpsert: true });
    const f = await load({ db, fetchImpl: () => page([product(1)], 1) });
    const r = await f.call({ mode: 'sync' });
    assert.deepStrictEqual(r.body.problems, ['aldi_sued: upsert failed']);
    assert.ok(!db.ops.some((o) => o.table === 'chain_offers' && o.kind === 'delete' && o.filters.some((x) => x[0] === 'eq')));
  });

  await t('Unbekannter Modus 400, GET 405, OPTIONS ok', async () => {
    const f = await load({ fetchImpl: () => page([], 0) });
    assert.strictEqual((await f.call({ mode: 'all' })).status, 400);
    assert.strictEqual((await f.call(null)).status, 400);
    assert.strictEqual((await f.call(null, 'GET')).status, 405);
    assert.strictEqual(f.calls.length, 0);
  });

  console.log(`test_kettenangebote_function: ok (${n})`);
})().catch((e) => { console.error(e); process.exit(1); });
