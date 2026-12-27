// backend_tests/test_prospekt_eingang_function.js
// Prüft die Edge Function supabase/functions/prospekt-eingang ohne Deno und ohne Netz.

const assert = require('assert');
const fs = require('fs');
const path = require('path');
const { stripTypeScriptTypes } = require('node:module');
if (typeof stripTypeScriptTypes !== 'function') {
  console.error('test_prospekt_eingang_function braucht Node >= 22.13 (stripTypeScriptTypes), läuft: ' + process.version);
  process.exit(1);
}

const SRC = path.join(__dirname, '..', 'supabase', 'functions', 'prospekt-eingang', 'index.ts');
const SECRET = 'x'.repeat(32);

async function load({ secret = SECRET, rpcError = null } = {}) {
  const calls = [];
  globalThis.Deno = {
    env: { get: (k) => ({ PROSPEKT_EINGANG_SECRET: secret ?? undefined, SUPABASE_URL: 'https://x.supabase.co', SUPABASE_SERVICE_ROLE_KEY: 'srv' }[k]) },
    serve: () => {},
  };
  globalThis.__createClient = () => ({
    rpc: async (name, args) => {
      calls.push({ name, args });
      return rpcError ? { data: null, error: { message: rpcError } } : { data: args.p_offers.length, error: null };
    },
  });
  const code = fs.readFileSync(SRC, 'utf8')
    .replace("import { createClient } from 'npm:@supabase/supabase-js@2';", 'const createClient = globalThis.__createClient;');
  const mod = await import('data:text/javascript;base64,' + Buffer.from(stripTypeScriptTypes(code) + `\n// ${Math.random()}`).toString('base64'));
  const call = async (body, { header = SECRET, method = 'POST' } = {}) => {
    const headers = header === null ? {} : { 'x-prospekt-secret': header };
    const payload = typeof body === 'string' ? body : JSON.stringify(body);
    const res = await mod.handle(new Request('https://f/prospekt-eingang', { method, headers, body: method === 'POST' ? payload : undefined }));
    return { status: res.status, body: await res.json() };
  };
  return { call, calls, mod };
}

const offer = (extra = {}) => ({ name: 'Butter', price_cents: 139, valid_from: '2026-12-28', valid_until: '2027-01-02', ...extra });
const body = (offers = [offer()]) => ({ retailer: 'lidl', offers });

(async () => {
  let n = 0;
  const t = async (name, fn) => { await fn(); n++; console.log('  ok', name); };

  await t('ohne oder mit zu kurzem Secret auf dem Server: 503', async () => {
    for (const secret of [null, '', 'kurz']) {
      const f = await load({ secret });
      assert.strictEqual((await f.call(body())).status, 503);
      assert.strictEqual(f.calls.length, 0);
    }
  });

  await t('falsches Secret 403, falsche Methode 405', async () => {
    const f = await load();
    for (const header of [null, 'y'.repeat(32), SECRET + 'x']) assert.strictEqual((await f.call(body(), { header })).status, 403);
    assert.strictEqual((await f.call(null, { method: 'GET' })).status, 405);
    assert.strictEqual(f.calls.length, 0);
  });

  await t('kaputte Anfragen und unbekannte Ketten: 400', async () => {
    const f = await load();
    for (const b of ['{', 'null', '[]', { retailer: 'unbekannt', offers: [] }, { retailer: 'lidl' }]) {
      assert.strictEqual((await f.call(b)).status, 400);
    }
    assert.strictEqual(f.calls.length, 0);
  });

  await t('gültige Lieferung: nur bekannte Felder gehen an replace_leaflet_offers', async () => {
    const f = await load();
    const r = await f.call(body([offer({ brand: ' Arla ', id: 5, retailer: 'penny' }), offer({ price_cents: null, app_price_cents: 88 })]));
    assert.deepStrictEqual(r, { status: 200, body: { stored: 2, rejected: 0 } });
    assert.strictEqual(f.calls[0].name, 'replace_leaflet_offers');
    assert.strictEqual(f.calls[0].args.p_retailer, 'lidl');
    const [first] = f.calls[0].args.p_offers;
    assert.strictEqual(first.brand, 'Arla');
    assert.ok(!('id' in first) && !('retailer' in first));
  });

  await t('Zeilenprüfung: Name, Preis, echtes Datum, Zeitraum', async () => {
    const { mod } = await load();
    assert.ok(mod.toRow(offer()));
    for (const bad of [{ name: ' ' }, { price_cents: null }, { price_cents: 1.5 }, { price_cents: 0 }, { valid_until: null },
      { valid_until: '2027-02-30' }, { valid_from: '2027-01-03' }]) {
      assert.strictEqual(mod.toRow(offer(bad)), null, JSON.stringify(bad));
    }
  });

  await t('einzelne schlechte Zeilen fallen weg, viele stoppen die Lieferung', async () => {
    const f = await load();
    const good = Array.from({ length: 19 }, () => offer());
    assert.deepStrictEqual((await f.call(body([...good, offer({ name: '' })]))).body, { stored: 19, rejected: 1 });
    assert.strictEqual((await f.call(body([offer(), offer({ name: '' })]))).status, 422);
    assert.strictEqual(f.calls.length, 1);
  });

  await t('Mengeneinbruch 409, Datenbankfehler 500 ohne Details', async () => {
    assert.strictEqual((await (await load({ rpcError: 'leaflet_offers_incomplete' })).call(body())).status, 409);
    const log = console.error;
    console.error = () => {};
    const r = await (await load({ rpcError: 'geheim' })).call(body());
    console.error = log;
    assert.strictEqual(r.status, 500);
    assert.ok(!JSON.stringify(r.body).includes('geheim'));
  });

  console.log(`prospekt-eingang: ${n} Tests ok`);
})().catch((e) => { console.error(e); process.exit(1); });
