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
const NOW = new Date('2026-12-28T05:15:00Z');
const run = (id, minutesAgo, note) => ({ id, at: new Date(NOW - minutesAgo * 60_000).toISOString(), note });

/** runs = Protokoll der letzten 20 h, before = Menge des letzten erfolgreichen Laufs. */
function fakeDb({ runs = [], before = null, rpcError = null, failUpsert = false } = {}) {
  const ops = [];
  const from = (table) => {
    const op = { table, kind: null, columns: null, filters: [], payload: null };
    ops.push(op);
    const result = () => {
      if (op.kind === 'select') return { data: op.columns === 'stored' ? (before == null ? [] : [{ stored: before }]) : runs, error: null };
      if (op.kind === 'insert' && op.single) return { data: { id: 30 }, error: null };
      if (op.kind === 'upsert' && failUpsert) return { error: { message: 'nope' } };
      return { data: null, error: null };
    };
    const b = {
      select(c) { if (!op.kind) { op.kind = 'select'; op.columns = c; } return b; },
      insert(p) { op.kind = 'insert'; op.payload = p; return b; },
      upsert(p, o) { op.kind = 'upsert'; op.payload = p; op.options = o; return b; },
      update(p) { op.kind = 'update'; op.payload = p; return b; },
      delete() { op.kind = 'delete'; return b; },
      single() { op.single = true; return b; },
      order() { return b; },
      limit() { return b; },
      then(res, rej) { return Promise.resolve(result()).then(res, rej); },
    };
    for (const f of ['eq', 'gte', 'lt', 'is']) b[f] = (c, v) => { op.filters.push([f, c, v]); return b; };
    return b;
  };
  const rpc = async (name, args) => {
    ops.push({ rpc: name, args });
    return rpcError ? { data: null, error: rpcError } : { data: { added: 1, version: 'abc' }, error: null };
  };
  return { from, rpc, ops };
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
    const res = await mod.handle(new Request('https://f/offene-preise', { method, headers: { 'Content-Type': 'application/json' }, body: method === 'POST' ? JSON.stringify(body) : undefined }), { now: NOW });
    return { status: res.status, body: await res.json().catch(() => null) };
  };
  return { call, calls, db, mod };
}

/** Tagesdatei mit n Preisen, die ersten drei am 27.12., der Rest am 1.10. */
const file = (n = 600, extra = {}) => ({
  format: 1, source: 'Open Prices / Open Food Facts', license: 'ODbL-1.0', days: 180,
  chains: ['aldi_sued', 'lidl'],
  products: [['4280001939547', 'Skyr Natur', 'Milbona', '500 g'], ['0011210002173', 'Möhren', null, null]],
  prices: Array.from({ length: n }, (_, i) => [i + 1, i % 2, 1, 169, i === 2 ? 1 : 0, i < 3 ? '2026-12-27' : '2026-10-01']),
  ...extra,
});
const answer = (body, status = 200) => () => new Response(typeof body === 'string' ? body : JSON.stringify(body), { status });
const isWrite = (o) => o.rpc || (o.table === 'open_prices' && o.kind !== 'select');

(async () => {
  let n = 0;
  const t = async (name, fn) => { await fn(); n++; console.log('  ok', name); };

  await t('Feste Adresse auf dem Datenbranch, nichts aus der Anfrage, nicht die Schnittstelle', async () => {
    const f = await load({ fetchImpl: answer(file()) });
    await f.call({ mode: 'sync', url: 'https://evil.example/x.json', branch: 'evil' });
    assert.deepStrictEqual(f.calls.map((c) => c.url), ['https://raw.githubusercontent.com/MagnusEVH/einkaufs-optimierer/preisdaten/offene-preise.json']);
    assert.strictEqual(f.calls[0].init.redirect, 'error');
    assert.ok(!fs.readFileSync(SRC, 'utf8').includes('openfoodfacts.org/api'));
  });

  await t('Einspielen: alle Zeilen über ingest_open_prices, Lauf protokolliert', async () => {
    const f = await load({ fetchImpl: answer(file()) });
    const r = await f.call({ mode: 'sync' });
    assert.deepStrictEqual(r.body, { stored: 600, result: { added: 1, version: 'abc' }, problem: null });
    const rpc = f.db.ops.find((o) => o.rpc);
    assert.strictEqual(rpc.rpc, 'ingest_open_prices');
    assert.deepStrictEqual(rpc.args.p_rows[0], {
      id: 1, product_code: '4280001939547', product_name: 'Skyr Natur', brand: 'Milbona', quantity: '500 g', chain: 'lidl', price_cents: 169, discounted: false, observed_on: '2026-12-27',
    });
    assert.strictEqual(rpc.args.p_rows[2].discounted, true);
    assert.ok(!f.db.ops.some((o) => o.table === 'open_prices'));
    assert.strictEqual(f.db.ops.find((o) => o.kind === 'insert').payload.note, 'running');
    assert.deepStrictEqual(f.db.ops.find((o) => o.kind === 'update').payload, { stored: 600, note: null });
  });

  await t('Datenbank ohne neue Migration: 30 Tage in open_prices, erst schreiben, dann Altes löschen', async () => {
    const f = await load({ db: fakeDb({ rpcError: { code: 'PGRST202' } }), fetchImpl: answer(file()) });
    assert.deepStrictEqual((await f.call({ mode: 'sync' })).body, { stored: 3, legacy: true, problem: null });
    const ops = f.db.ops.filter((o) => o.table === 'open_prices');
    assert.deepStrictEqual(ops.map((o) => o.kind), ['upsert', 'delete']);
    assert.strictEqual(ops[0].payload.length, 3);
    assert.deepStrictEqual(ops[1].filters, [['lt', 'fetched_at', NOW.toISOString()]]);

    const g = await load({ db: fakeDb({ rpcError: { code: 'PGRST202' }, failUpsert: true }), fetchImpl: answer(file()) });
    assert.strictEqual((await g.call({ mode: 'sync' })).body.problem, 'upsert failed');
    assert.ok(!g.db.ops.some((o) => o.table === 'open_prices' && o.kind === 'delete'), 'nichts gelöscht');
  });

  await t('Unbrauchbare Datei: Problem gemeldet, nichts geschrieben', async () => {
    const broken = (i, v) => { const f = file(); for (let k = 0; k < 10; k++) f.prices[k][i] = v; return f; };
    const cases = [
      [answer('x', 404), 'file: HTTP 404'],
      [() => { throw new TypeError('net'); }, 'file: fetch failed'],
      [answer('<html>'), 'file: no JSON'],
      [answer('null'), 'file: unknown format'],
      [answer(file(600, { format: 2 })), 'file: unknown format'],
      [answer('"' + 'x'.repeat(8_000_001) + '"'), 'file: too large'],
      [answer(file(499)), 'file: too few prices'],
      [answer(file(60_001)), 'file: too many prices'],
      [answer(broken(3, 0)), 'file: too many invalid prices'],
      [answer(broken(5, '2027-01-15')), 'file: too many invalid prices'],
      [answer(broken(2, 9)), 'file: too many invalid prices'],
      [answer(file(600, { chains: ['x', 'Lidl; drop'] })), 'file: too many invalid prices'],
      [answer({ ...file(), prices: file().prices.map((p) => [...p.slice(0, 5), '2026-12-01']) }), 'file: outdated'],
    ];
    for (const [fetchImpl, problem] of cases) {
      const f = await load({ fetchImpl });
      const r = await f.call({ mode: 'sync' });
      assert.deepStrictEqual([r.status, r.body], [200, { stored: 0, problem }]);
      assert.ok(!f.db.ops.some(isWrite), problem);
      assert.deepStrictEqual(f.db.ops.find((o) => o.kind === 'update').payload, { stored: 0, note: problem });
    }
  });

  await t('Mengeneinbruch gegenüber dem letzten Lauf: nicht einspielen', async () => {
    const f = await load({ db: fakeDb({ before: 1000 }), fetchImpl: answer(file(699)) });
    assert.strictEqual((await f.call({ mode: 'sync' })).body.problem, 'file: only 699 prices, before 1000');
    assert.ok(!f.db.ops.some(isWrite));
    const q = f.db.ops.find((o) => o.columns === 'stored');
    assert.deepStrictEqual(q.filters, [['is', 'note', null], ['gte', 'at', '2026-12-21T05:15:00.000Z']], 'nur erfolgreiche Läufe der letzten 7 Tage');
    const g = await load({ db: fakeDb({ before: 1000 }), fetchImpl: answer(file(700)) });
    assert.strictEqual((await g.call({ mode: 'sync' })).body.problem, null);
  });

  await t('Fehler beim Einspielen wird gemeldet, kein Rückfall', async () => {
    const f = await load({ db: fakeDb({ rpcError: { code: '23514', message: 'geheim' } }), fetchImpl: answer(file()) });
    assert.deepStrictEqual((await f.call({ mode: 'sync' })).body, { stored: 0, problem: 'ingest failed (23514)' });
    assert.ok(!f.db.ops.some((o) => o.table === 'open_prices'));
  });

  await t('Drossel: Erfolg 20 h, Fehler 30 min, höchstens 3 Fehlversuche', async () => {
    const reason = async (runs) => {
      const f = await load({ db: fakeDb({ runs }), fetchImpl: answer(file()) });
      const r = await f.call({ mode: 'sync' });
      if (r.body.skipped) assert.strictEqual(f.calls.length, 0);
      return r.body.skipped ? r.body.reason : 'lief';
    };
    assert.strictEqual(await reason([run(1, 600, null)]), 'ran recently');
    assert.strictEqual(await reason([run(1, 29, 'file: HTTP 404')]), 'retry later');
    assert.strictEqual(await reason([run(1, 31, 'file: HTTP 404'), run(2, 90, 'running')]), 'lief');
    assert.strictEqual(await reason([run(1, 31, 'x'), run(2, 90, 'x'), run(3, 150, 'x')]), 'too many failures');
  });

  await t('Modus und Methode', async () => {
    const f = await load({ fetchImpl: answer(file()) });
    assert.strictEqual((await f.call({ mode: 'x' })).status, 400);
    assert.strictEqual((await f.call(null, 'GET')).status, 405);
    assert.strictEqual(f.calls.length, 0);
  });

  console.log(`test_offene_preise_function: ok (${n})`);
})().catch((e) => { console.error(e); process.exit(1); });
