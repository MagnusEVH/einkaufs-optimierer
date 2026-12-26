// backend_tests/test_angebotsmelder_function.js
// Prüft die Edge Function supabase/functions/angebotsmelder ohne Deno und ohne
// Netz: Typen werden mit Node entfernt, Deno/Supabase/fetch sind Attrappen.
// Schwerpunkt Preisverlauf: Der tägliche Lauf schreibt jeden Treffer auch in
// offer_price_history (nur anhängen) und räumt dort nach 2 Jahren auf.

const assert = require('assert');
const fs = require('fs');
const path = require('path');
const { stripTypeScriptTypes } = require('node:module');
if (typeof stripTypeScriptTypes !== 'function') {
  console.error('test_angebotsmelder_function braucht Node >= 22.13 (stripTypeScriptTypes), läuft: ' + process.version);
  process.exit(1);
}

const SRC = path.join(__dirname, '..', 'supabase', 'functions', 'angebotsmelder', 'index.ts');

/** Supabase-Attrappe: zeichnet jeden Aufruf auf, Antworten je Tabelle + Art. */
function fakeDb(watches, runs = []) {
  const calls = [];
  const from = (table) => {
    const st = { table, op: 'select', args: [], filters: [] };
    const b = {
      select: (...a) => { if (st.op === 'select') st.args = a; return b; },
      insert: (...a) => { st.op = 'insert'; st.args = a; return b; },
      upsert: (...a) => { st.op = 'upsert'; st.args = a; return b; },
      update: (...a) => { st.op = 'update'; st.args = a; return b; },
      delete: () => { st.op = 'delete'; return b; },
      eq: (...a) => { st.filters.push(['eq', ...a]); return b; },
      gte: (...a) => { st.filters.push(['gte', ...a]); return b; },
      lt: (...a) => { st.filters.push(['lt', ...a]); return b; },
      is: (...a) => { st.filters.push(['is', ...a]); return b; },
      single: () => b,
      then: (ok, fail) => {
        calls.push(st);
        let res = { data: null, error: null };
        if (table === 'offer_melder_runs' && st.op === 'select') res = { data: runs, error: null };
        if (table === 'offer_melder_runs' && st.op === 'insert') res = { data: { id: 7 }, error: null };
        if (table === 'offer_watches') res = { data: watches, error: null };
        return Promise.resolve(res).then(ok, fail);
      },
    };
    return b;
  };
  return { calls, client: { from } };
}

async function loadFunction(db, fetchImpl) {
  let handler;
  globalThis.Deno = {
    env: { get: (k) => ({ SUPABASE_URL: 'https://x.supabase.co', SUPABASE_SERVICE_ROLE_KEY: 'srv' }[k]) },
    serve: (h) => { handler = h; },
  };
  globalThis.__createClient = () => db.client;
  globalThis.fetch = fetchImpl;
  let code = fs.readFileSync(SRC, 'utf8');
  code = code.replace(/import \{ createClient, type SupabaseClient \} from 'npm:@supabase\/supabase-js@2';/,
    'const createClient = globalThis.__createClient;');
  assert.ok(!code.includes("from 'npm:"), 'Import ersetzt');
  const js = stripTypeScriptTypes(code);
  await import('data:text/javascript;base64,' + Buffer.from(js + `\n// ${Math.random()}`).toString('base64'));
  return (body) => handler(new Request('https://f/angebotsmelder', {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body),
  }));
}

const page = '<script type="application/json">{"config":{"apiKey":"A","clientKey":"C"}}</script>';
const offer = {
  id: 501,
  brand: { name: 'Monster Energy' },
  product: { name: 'Energy Drink' },
  advertisers: [{ uniqueName: 'rewe', name: 'REWE' }],
  price: 0.99,
  oldPrice: 1.49,
  referencePrice: 1.98,
  unit: { shortName: 'l' },
  description: 'versch. Sorten',
  validityDates: [{ from: '2026-12-14T00:00:00Z', to: '2026-12-19T23:59:59Z' }],
};

(async () => {
  // setTimeout(1,5 s) zwischen den Abfragen überspringen
  const realTimeout = globalThis.setTimeout;
  globalThis.setTimeout = (fn) => realTimeout(fn, 0);

  const db = fakeDb([{ brand: 'Monster Energy', product: 'Energy Drink', zip: '55411' }]);
  const call = await loadFunction(db, async (url) => {
    const u = String(url);
    if (u === 'https://www.marktguru.de/') return new Response(page);
    if (u.startsWith('https://api.marktguru.de/')) return new Response(JSON.stringify({ results: [offer] }));
    throw new Error('unerwarteter Abruf ' + u);
  });
  const res = await call({ mode: 'daily' });
  const body = await res.json();
  assert.strictEqual(res.status, 200, JSON.stringify(body));
  assert.strictEqual(body.hits, 1);

  const hits = db.calls.find((c) => c.table === 'offer_hits' && c.op === 'upsert');
  const hist = db.calls.find((c) => c.table === 'offer_price_history' && c.op === 'upsert');
  assert.ok(hits, 'Treffer gespeichert');
  assert.ok(hist, 'Verlauf geschrieben');
  assert.deepStrictEqual(hist.args[1], { onConflict: 'offer_id,zip', ignoreDuplicates: true }, 'nur anhängen, nie überschreiben');
  const row = hist.args[0][0];
  assert.strictEqual(row.offer_id, 501);
  assert.strictEqual(row.price_cents, 99);
  assert.strictEqual(row.old_price_cents, 149);
  assert.strictEqual(row.chain, 'rewe');
  assert.strictEqual(row.valid_from, '2026-12-14');
  assert.ok(!('description' in row), 'keine Beschreibung im Verlauf');

  // Aufräumen nach 2 Jahren, nicht nach einer Woche
  const cleanups = db.calls.filter((c) => c.table === 'offer_price_history' && c.op === 'delete');
  assert.strictEqual(cleanups.length, 2);
  const cutoff = cleanups[0].filters.find((f) => f[0] === 'lt')[2];
  const days = (Date.now() - Date.parse(cutoff)) / 86400_000;
  assert.ok(days > 728 && days < 732, `Grenze ${cutoff} ist ~2 Jahre zurück`);

  // --- Wiederholung und Drossel ---
  const mg = (search) => {
    const urls = [];
    const impl = async (url) => {
      const u = String(url);
      if (u === 'https://www.marktguru.de/') return new Response(page);
      urls.push(new URL(u).searchParams.get('q'));
      return search(urls.length);
    };
    return { urls, impl };
  };
  const ok = () => new Response(JSON.stringify({ results: [] }));
  const bad = () => new Response('x', { status: 500 });
  const run = (minutesAgo, note, extra = {}) => ({ id: 1, at: new Date(Date.now() - minutesAgo * 60_000).toISOString(), note, requests: 0, done: null, ...extra });
  const watch = (n) => Array.from({ length: n }, (_, i) => ({ brand: `Marke ${i}`, product: '*', zip: '55411' }));
  const go = async (watches, runs, search) => {
    const d = fakeDb(watches, runs);
    const m = mg(search);
    const r = await (await loadFunction(d, m.impl))({ mode: 'daily' });
    const logs = d.calls.filter((c) => c.table === 'offer_melder_runs' && c.op === 'update');
    return { body: await r.json(), status: r.status, urls: m.urls, log: logs.at(-1)?.args[0] };
  };

  for (const [runs, reason] of [
    [[run(600, null)], 'ran recently'],
    [[run(10, 'marktguru: HTTP 500 (1×)')], 'retry later'],
    [[run(40, 'x'), run(100, 'running'), run(200, 'x')], 'too many failures'],
  ]) {
    const r = await go(watch(1), runs, ok);
    assert.deepStrictEqual(r.body, { skipped: reason });
    assert.strictEqual(r.urls.length, 0, 'keine Abfrage bei marktguru');
  }

  // Ein Ziel scheitert: Fehler ohne Marke und PLZ gemeldet, Erledigtes gemerkt
  let r = await go(watch(3), [], (n) => (n === 2 ? bad() : ok()));
  assert.deepStrictEqual(r.body.problems, ['marktguru: HTTP 500 (1×)']);
  assert.deepStrictEqual(r.log.done, ['Marke 0|55411', 'Marke 2|55411']);
  assert.ok(!JSON.stringify(r.body).includes('55411'), 'öffentliche Antwort ohne PLZ');
  // Wiederholung fragt nur das Fehlende ab
  r = await go(watch(3), [run(45, r.log.note, { requests: 3, done: r.log.done })], ok);
  assert.deepStrictEqual(r.urls, ['Marke 1']);
  assert.strictEqual(r.log.note, null);

  // marktguru gestört: nach 3 Fehlern in Folge Schluss
  r = await go(watch(20), [], bad);
  assert.strictEqual(r.urls.length, 3);
  assert.strictEqual(r.log.note, 'marktguru: HTTP 500 (3×)');

  // Tagesmenge bleibt 200, auch über Wiederholungen
  r = await go(watch(250), [run(45, 'x', { requests: 195, done: watch(190).map((w) => `${w.brand}|${w.zip}`) })], ok);
  assert.strictEqual(r.urls.length, 5);
  assert.strictEqual(r.log.note, null, 'für heute fertig');

  // Zeitbudget: Rest beim nächsten Anstoß, kein Fehler
  const realNow = Date.now;
  let clock = realNow();
  Date.now = () => clock;
  r = await go(watch(10), [], () => { clock += 20_000; return ok(); });
  Date.now = realNow;
  assert.strictEqual(r.urls.length, 4);
  assert.deepStrictEqual([r.body.remaining, r.body.problems, r.log.note], [6, [], 'weiter: 6 offen']);

  globalThis.setTimeout = realTimeout;
  console.log('✅ test_angebotsmelder_function: Preisverlauf wird angehängt, Aufräumen nach 2 Jahren, Wiederholung nur für Fehlendes');
})().catch((e) => {
  console.error('❌ test_angebotsmelder_function:', e);
  process.exit(1);
});
