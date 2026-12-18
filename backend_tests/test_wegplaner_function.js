// backend_tests/test_wegplaner_function.js
// Prüft die Edge Function supabase/functions/wegplaner ohne Deno und ohne Netz:
// TypeScript-Typen werden mit Node entfernt, Deno/Supabase/fetch sind Attrappen.
// Außerdem: kein ORS-Schlüssel und kein ORS-Aufruf außerhalb der Funktion.

const assert = require('assert');
const fs = require('fs');
const path = require('path');
const { execSync } = require('child_process');
const { stripTypeScriptTypes } = require('node:module');
if (typeof stripTypeScriptTypes !== 'function') {
  console.error('test_wegplaner_function braucht Node >= 22.13 (stripTypeScriptTypes), läuft: ' + process.version);
  process.exit(1);
}

const ROOT = path.join(__dirname, '..');
const SRC = path.join(ROOT, 'supabase', 'functions', 'wegplaner', 'index.ts');

// quotaImpl(args) bildet die RPC use_map_quota nach; Standard: alles erlaubt.
async function loadFunction({ user = { id: 'u1' }, orsKey = 'TEST-KEY', fetchImpl, quotaImpl = () => ({ data: { ok: true }, error: null }) }) {
  let handler;
  const calls = [];
  const rpcCalls = [];
  globalThis.Deno = {
    env: { get: (k) => ({ ORS_API_KEY: orsKey, SUPABASE_URL: 'https://x.supabase.co', SUPABASE_SERVICE_ROLE_KEY: 'srv' }[k]) },
    serve: (h) => { handler = h; },
  };
  globalThis.__createClient = () => ({
    auth: { getUser: async (t) => ({ data: { user: t === 'good' ? user : null } }) },
    rpc: async (name, args) => { rpcCalls.push({ name, args }); return quotaImpl(args); },
  });
  globalThis.fetch = async (url, init) => { calls.push({ url, init }); return fetchImpl(url, init); };

  let code = fs.readFileSync(SRC, 'utf8');
  code = code.replace(/import \{ createClient \} from 'npm:@supabase\/supabase-js@2';/, 'const createClient = globalThis.__createClient;');
  const js = stripTypeScriptTypes(code);
  await import('data:text/javascript;base64,' + Buffer.from(js + `\n// ${Math.random()}`).toString('base64'));
  const call = async (body, token = 'good', method = 'POST') => {
    const res = await handler(new Request('https://f/wegplaner', {
      method,
      headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
      body: method === 'POST' ? JSON.stringify(body) : undefined,
    }));
    return { status: res.status, body: res.status === 200 && method === 'OPTIONS' ? null : await res.json().catch(() => null) };
  };
  return { call, calls, rpcCalls };
}

const okJson = (data) => new Response(JSON.stringify(data), { status: 200, headers: { 'Content-Type': 'application/json' } });

(async () => {
  let n = 0;
  const t = async (name, fn) => { await fn(); n++; console.log('  ok', name); };

  await t('ohne Konto: 401, ORS wird nicht gefragt', async () => {
    const f = await loadFunction({ fetchImpl: () => okJson({}) });
    const r = await f.call({ mode: 'geocode', text: 'Bingen' }, 'bad');
    assert.strictEqual(r.status, 401);
    assert.strictEqual(f.calls.length, 0);
  });

  await t('ohne Konto und ohne Geheimnis: 401 (Einrichtung bleibt verborgen)', async () => {
    const f = await loadFunction({ orsKey: null, fetchImpl: () => okJson({}) });
    const r = await f.call({ mode: 'geocode', text: 'Bingen' }, 'bad');
    assert.strictEqual(r.status, 401);
  });

  await t('Body null oder kein Objekt: 400 statt Absturz', async () => {
    const f = await loadFunction({ fetchImpl: () => okJson({}) });
    assert.strictEqual((await f.call(null)).status, 400);
    assert.strictEqual((await f.call('text')).status, 400);
  });

  await t('Zeitüberschreitung bei ORS: 504, Fehlertext ohne Interna', async () => {
    const f = await loadFunction({
      fetchImpl: () => { const e = new Error('timeout'); e.name = 'TimeoutError'; throw e; },
    });
    const r = await f.call({ mode: 'matrix', points: [[50, 7], [50, 7.1]] });
    assert.strictEqual(r.status, 504);
    assert.deepStrictEqual(r.body, { error: 'ors timeout' });
    assert.ok(f.calls[0].init.signal, 'Anfrage hat ein Zeitlimit');
  });

  await t('ohne Geheimnis: 500, ORS wird nicht gefragt', async () => {
    const f = await loadFunction({ orsKey: null, fetchImpl: () => okJson({}) });
    const r = await f.call({ mode: 'geocode', text: 'Bingen' });
    assert.strictEqual(r.status, 500);
    assert.strictEqual(f.calls.length, 0);
  });

  await t('geocode: Deutschland, Schlüssel im Header, Ergebnis lat/lon', async () => {
    const f = await loadFunction({
      fetchImpl: () => okJson({ features: [{ properties: { label: 'Bingen am Rhein' }, geometry: { coordinates: [7.9, 49.96] } }] }),
    });
    const r = await f.call({ mode: 'geocode', text: 'Bingen' });
    assert.strictEqual(r.status, 200);
    assert.deepStrictEqual(r.body.results, [{ label: 'Bingen am Rhein', lat: 49.96, lon: 7.9 }]);
    const c = f.calls[0];
    assert.ok(c.url.startsWith('https://api.openrouteservice.org/geocode/search?'));
    assert.ok(c.url.includes('boundary.country=DE'));
    assert.ok(!c.url.includes('TEST-KEY'), 'Schlüssel nicht in der URL');
    assert.strictEqual(c.init.headers.Authorization, 'TEST-KEY');
  });

  await t('geocode: zu kurzer Text wird abgelehnt', async () => {
    const f = await loadFunction({ fetchImpl: () => okJson({}) });
    assert.strictEqual((await f.call({ mode: 'geocode', text: 'ab' })).status, 400);
  });

  await t('matrix: lat/lon → lon/lat, Profil, Ergebnis durchgereicht', async () => {
    const f = await loadFunction({ fetchImpl: () => okJson({ distances: [[0, 1200], [1300, 0]], durations: [[0, 90], [95, 0]] }) });
    const r = await f.call({ mode: 'matrix', points: [[49.96, 7.9], [50.0, 7.95]], profile: 'bike' });
    assert.strictEqual(r.status, 200);
    assert.deepStrictEqual(r.body.distances, [[0, 1200], [1300, 0]]);
    const c = f.calls[0];
    assert.strictEqual(c.url, 'https://api.openrouteservice.org/v2/matrix/cycling-regular');
    assert.deepStrictEqual(JSON.parse(c.init.body).locations, [[7.9, 49.96], [7.95, 50.0]]);
  });

  await t('matrix: Grenzen (1 Punkt, 51 Punkte, kaputte Punkte)', async () => {
    const f = await loadFunction({ fetchImpl: () => okJson({}) });
    assert.strictEqual((await f.call({ mode: 'matrix', points: [[50, 7]] })).status, 400);
    const many = Array.from({ length: 51 }, (_, i) => [50, 7 + i / 100]);
    assert.strictEqual((await f.call({ mode: 'matrix', points: many })).status, 400);
    assert.strictEqual((await f.call({ mode: 'matrix', points: [[50, 7], [500, 7]] })).status, 400);
    assert.strictEqual((await f.call({ mode: 'matrix', points: [[50, 7], ['x', 7]] })).status, 400);
    assert.strictEqual(f.calls.length, 0);
  });

  await t('ORS-Fehler wird als 502 gemeldet, unbekannter Modus 400', async () => {
    const f = await loadFunction({ fetchImpl: () => new Response('quota', { status: 429 }) });
    assert.strictEqual((await f.call({ mode: 'matrix', points: [[50, 7], [50, 7.1]] })).status, 502);
    assert.strictEqual((await f.call({ mode: 'route' })).status, 400);
  });

  await t('Tageslimit: zählt mit Konto-ID und festen Grenzen vor dem ORS-Aufruf', async () => {
    const f = await loadFunction({ fetchImpl: () => okJson({ distances: [], durations: [] }) });
    await f.call({ mode: 'matrix', points: [[50, 7], [50, 7.1]], user_id: 'u2', limit: 9999 });
    await f.call({ mode: 'geocode', text: 'Bingen' });
    assert.deepStrictEqual(f.rpcCalls.map((c) => c.name), ['use_map_quota', 'use_map_quota']);
    assert.deepStrictEqual(f.rpcCalls[0].args, { p_user: 'u1', p_kind: 'matrix', p_user_limit: 40, p_total_limit: 450 }, 'Body kann Konto und Grenze nicht setzen');
    assert.deepStrictEqual(f.rpcCalls[1].args, { p_user: 'u1', p_kind: 'geocode', p_user_limit: 30, p_total_limit: 900 });
  });

  await t('Tageslimit Konto erreicht: 429 scope user, ORS wird nicht gefragt', async () => {
    const f = await loadFunction({ fetchImpl: () => okJson({}), quotaImpl: () => ({ data: { ok: false, reason: 'user' }, error: null }) });
    const r = await f.call({ mode: 'matrix', points: [[50, 7], [50, 7.1]] });
    assert.strictEqual(r.status, 429);
    assert.deepStrictEqual(r.body, { error: 'daily limit', scope: 'user', limit: 40 });
    const g = await f.call({ mode: 'geocode', text: 'Bingen' });
    assert.strictEqual(g.status, 429);
    assert.strictEqual(f.calls.length, 0);
  });

  await t('Gesamtlimit erreicht: 429 scope total', async () => {
    const f = await loadFunction({ fetchImpl: () => okJson({}), quotaImpl: () => ({ data: { ok: false, reason: 'total' }, error: null }) });
    const r = await f.call({ mode: 'geocode', text: 'Bingen' });
    assert.strictEqual(r.status, 429);
    assert.strictEqual(r.body.scope, 'total');
    assert.strictEqual(f.calls.length, 0);
  });

  await t('Zähler nicht erreichbar: 503, ORS wird nicht gefragt (fail closed)', async () => {
    for (const quotaImpl of [() => ({ data: null, error: { message: 'down' } }), () => ({ data: null, error: null })]) {
      const f = await loadFunction({ fetchImpl: () => okJson({}), quotaImpl });
      const r = await f.call({ mode: 'matrix', points: [[50, 7], [50, 7.1]] });
      assert.strictEqual(r.status, 503);
      assert.strictEqual(f.calls.length, 0);
    }
  });

  await t('Ungültige Anfragen und Unangemeldete verbrauchen kein Kontingent', async () => {
    const f = await loadFunction({ fetchImpl: () => okJson({}) });
    await f.call({ mode: 'geocode', text: 'ab' });
    await f.call({ mode: 'matrix', points: [[50, 7]] });
    await f.call({ mode: 'route' });
    await f.call({ mode: 'geocode', text: 'Bingen' }, 'bad');
    assert.strictEqual(f.rpcCalls.length, 0);
  });

  await t('kein ORS-Schlüssel und kein ORS-Aufruf außerhalb der Funktion (G9)', () => {
    const files = execSync('git ls-files', { cwd: ROOT, encoding: 'utf8' }).split('\n').filter(Boolean);
    const offenders = [];
    for (const f of files) {
      if (!/\.(dart|js|ts|mjs|json|md|html|yml|yaml|sql)$/.test(f)) continue;
      const text = fs.readFileSync(path.join(ROOT, f), 'utf8');
      // Alte ORS-Schlüssel beginnen so, neue sind base64-JSON mit "org"
      if (/5b3ce3597851110001cf6248[0-9a-f]{8,}/.test(text) || /eyJvcmciOi[A-Za-z0-9+/=]{10,}/.test(text)) offenders.push(`${f}: Schlüssel?`);
      const isFunction = f.startsWith('supabase/functions/wegplaner/');
      const isThisTest = f === 'backend_tests/test_wegplaner_function.js';
      if (!isFunction && !isThisTest && f.startsWith('app/') && text.includes('api.openrouteservice.org')) offenders.push(`${f}: ruft ORS direkt`);
    }
    assert.deepStrictEqual(offenders, []);
  });

  console.log(`test_wegplaner_function: ok (${n})`);
})().catch((e) => { console.error(e); process.exit(1); });
