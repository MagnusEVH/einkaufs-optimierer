// backend_tests/test_bon_eingang_function.js
// Prüft die Edge Function supabase/functions/bon-eingang ohne Deno und ohne Netz.

const assert = require('assert');
const fs = require('fs');
const path = require('path');
const { stripTypeScriptTypes } = require('node:module');
if (typeof stripTypeScriptTypes !== 'function') {
  console.error('test_bon_eingang_function braucht Node >= 22.13 (stripTypeScriptTypes), läuft: ' + process.version);
  process.exit(1);
}

const SRC = path.join(__dirname, '..', 'supabase', 'functions', 'bon-eingang', 'index.ts');
const NOW = new Date('2026-12-18T12:00:00Z');
const SECRET = 'x'.repeat(32);
const CODE = '0a1b2c3d4e5f';
const PDF = Buffer.from('%PDF-1.4 eBon REWE').toString('base64');

function fakeDb({ owner = 'user-1', pending = 0 } = {}) {
  const ops = [];
  const from = (table) => {
    const op = { table, kind: null, filters: [], payload: null };
    ops.push(op);
    const result = () => {
      if (op.kind === 'select' && table === 'receipt_inbox_codes') return { data: owner && op.filters.some((f) => f[2] === CODE) ? { user_id: owner } : null, error: null };
      if (op.kind === 'select') return { count: pending, data: null, error: null };
      return { data: null, error: null };
    };
    const b = {
      select() { if (!op.kind) op.kind = 'select'; return b; },
      insert(p) { op.kind = 'insert'; op.payload = p; return b; },
      delete() { op.kind = 'delete'; return b; },
      eq(c, v) { op.filters.push(['eq', c, v]); return b; },
      lt(c, v) { op.filters.push(['lt', c, v]); return b; },
      maybeSingle() { return b; },
      then(res, rej) { return Promise.resolve(result()).then(res, rej); },
    };
    return b;
  };
  return { from, ops };
}

async function load({ secret = SECRET, db = fakeDb(), noSecret = false } = {}) {
  if (noSecret) secret = undefined;
  globalThis.Deno = {
    env: { get: (k) => ({ BON_EINGANG_SECRET: secret, SUPABASE_URL: 'https://x.supabase.co', SUPABASE_SERVICE_ROLE_KEY: 'srv' }[k]) },
    serve: () => {},
  };
  globalThis.__createClient = () => db;
  let code = fs.readFileSync(SRC, 'utf8');
  code = code.replace(/import \{ createClient, type SupabaseClient \} from 'npm:@supabase\/supabase-js@2';/, 'const createClient = globalThis.__createClient;');
  const mod = await import('data:text/javascript;base64,' + Buffer.from(stripTypeScriptTypes(code) + `\n// ${Math.random()}`).toString('base64'));
  const call = async (body, { header = SECRET, method = 'POST' } = {}) => {
    const headers = { 'Content-Type': 'application/json' };
    if (header !== null) headers['x-bon-secret'] = header;
    const res = await mod.handle(new Request('https://f/bon-eingang', { method, headers, body: method === 'POST' ? JSON.stringify(body) : undefined }), { now: NOW });
    return { status: res.status, body: await res.json() };
  };
  return { call, db, mod };
}

const mail = (extra = {}) => ({
  to: `projekt+${CODE}@example.org`,
  subject: 'Dein REWE eBon',
  attachments: [{ filename: 'ebon.pdf', content_type: 'application/pdf', base64: PDF }],
  ...extra,
});

(async () => {
  let n = 0;
  const t = async (name, fn) => { await fn(); n++; console.log('  ok', name); };

  await t('ohne Secret auf dem Server: 503, nichts geht rein', async () => {
    for (const s of [null, '', 'kurz']) {
      const f = await load(s === null ? { noSecret: true } : { secret: s });
      assert.strictEqual((await f.call(mail())).status, 503);
      assert.strictEqual(f.db.ops.length, 0);
    }
  });

  await t('falsches oder fehlendes Secret: 403', async () => {
    const f = await load();
    assert.strictEqual((await f.call(mail(), { header: 'y'.repeat(32) })).status, 403);
    assert.strictEqual((await f.call(mail(), { header: null })).status, 403);
    assert.strictEqual((await f.call(mail(), { header: SECRET + 'x' })).status, 403);
    assert.strictEqual(f.db.ops.length, 0);
  });

  await t('gültige Mail: PDF beim richtigen Konto, nur PDF und Betreff', async () => {
    const f = await load();
    const r = await f.call(mail());
    assert.deepStrictEqual(r.body, { stored: 1 });
    const ins = f.db.ops.find((o) => o.kind === 'insert');
    assert.deepStrictEqual(ins.payload, [{ user_id: 'user-1', subject: 'Dein REWE eBon', filename: 'ebon.pdf', pdf_base64: PDF, received_at: NOW.toISOString() }]);
  });

  await t('Code aus der Liste, Groß/klein egal', async () => {
    const f = await load();
    const r = await f.call(mail({ to: ['ich@example.org', `Projekt <PROJEKT+${CODE.toUpperCase()}@example.org>`] }));
    assert.deepStrictEqual(r.body, { stored: 1 });
  });

  await t('ohne oder unbekannter Code: still verworfen', async () => {
    const f = await load();
    assert.deepStrictEqual((await f.call(mail({ to: 'projekt@example.org' }))).body, { stored: 0, reason: 'no code' });
    assert.deepStrictEqual((await f.call(mail({ to: 'projekt+ffffffffffff@example.org' }))).body, { stored: 0, reason: 'unknown code' });
    assert.ok(!f.db.ops.some((o) => o.kind === 'insert'));
  });

  await t('keine PDFs: Bilder, Fake-PDF, kaputtes Base64, zu groß', async () => {
    const f = await load();
    const bad = [
      { filename: 'a.png', base64: Buffer.from('\x89PNG....').toString('base64') },
      { filename: 'b.pdf', content_type: 'application/pdf', base64: Buffer.from('<html>').toString('base64') },
      { filename: 'c.pdf', base64: 'JVBERi0<script>' },
      { filename: 'd.pdf', base64: 'JVBERi0' + 'A'.repeat(2_800_000) },
    ];
    assert.deepStrictEqual((await f.call(mail({ attachments: bad }))).body, { stored: 0, reason: 'no pdf' });
  });

  await t('höchstens 5 PDFs je Mail, höchstens 50 offen', async () => {
    const f = await load();
    const many = Array.from({ length: 8 }, (_, i) => ({ filename: `${i}.pdf`, base64: PDF }));
    assert.deepStrictEqual((await f.call(mail({ attachments: many }))).body, { stored: 5 });
    const g = await load({ db: fakeDb({ pending: 48 }) });
    assert.deepStrictEqual((await g.call(mail({ attachments: many }))).body, { stored: 2 });
    const h = await load({ db: fakeDb({ pending: 50 }) });
    assert.deepStrictEqual((await h.call(mail())).body, { stored: 0, reason: 'inbox full' });
  });

  await t('räumt Bons älter als 30 Tage ab', async () => {
    const f = await load();
    await f.call(mail());
    const del = f.db.ops.find((o) => o.kind === 'delete');
    assert.deepStrictEqual(del.filters, [['lt', 'received_at', '2026-11-18T12:00:00.000Z']]);
  });

  await t('Hilfsfunktionen, GET 405, kaputter Body 400', async () => {
    const f = await load();
    assert.strictEqual(f.mod.sameSecret('abc', 'abc'), true);
    assert.strictEqual(f.mod.sameSecret('abc', 'abd'), false);
    assert.strictEqual(f.mod.sameSecret('', ''), false);
    assert.strictEqual(f.mod.inboxCode(null), null);
    assert.strictEqual((await f.call(null, { method: 'GET' })).status, 405);
    assert.strictEqual((await f.call([1, 2])).status, 400);
  });

  console.log(`test_bon_eingang_function: ok (${n})`);
})().catch((e) => { console.error(e); process.exit(1); });
