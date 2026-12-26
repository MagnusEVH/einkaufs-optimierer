// supabase/tests/groesse.mjs
//
// Misst Speicher und übertragene Bytes: bisheriges Format (open_prices, eine
// Zeile je Beobachtung mit allen Texten) gegen das neue (Schema open_data).
// Von Hand starten, nicht Teil von npm test:
//
//   node groesse.mjs [offene-preise.json]
//
// Ohne Datei nur das Rechenmodell, mit Tagesdatei zusätzlich echte Daten.
// Größen: pg_total_relation_size (Tabelle, Indizes, TOAST) nach VACUUM.

import { PGlite } from '@electric-sql/pglite';
import { readFileSync, readdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { gzipSync } from 'node:zlib';

const here = dirname(fileURLToPath(import.meta.url));
const migrations = join(here, '..', 'migrations');
const NEW = '20261227000002';

async function open(withNew) {
  const db = new PGlite();
  await db.exec(readFileSync(join(here, 'supabase_shim.sql'), 'utf8'));
  for (const f of readdirSync(migrations).filter((f) => f.endsWith('.sql') && (withNew || f < NEW)).sort()) {
    await db.exec(readFileSync(join(migrations, f), 'utf8'));
  }
  return db;
}
const value = async (db, sql, params) => Object.values((await db.query(sql, params)).rows[0])[0];
async function sizes(db, tables) {
  await db.exec('vacuum analyze');
  const out = {};
  for (const t of tables) out[t] = Number(await value(db, `select pg_total_relation_size('${t}')`));
  return out;
}
const sum = (o) => Object.values(o).reduce((a, b) => a + b, 0);
const OPEN_DATA = ['products', 'chains', 'current_prices', 'price_history', 'state'].map((t) => `open_data.${t}`);

const nf = (n, d = 0) => n.toLocaleString('de-DE', { maximumFractionDigits: d, minimumFractionDigits: d });
const kb = (b) => (b >= 10 * 1024 * 1024 ? `${nf(b / 1024 / 1024, 1)} MB` : b >= 10240 ? `${nf(b / 1024)} KB` : `${nf(b)} B`);
const line = (name, before, after) => console.log(`  ${name.padEnd(52)} ${kb(before).padStart(10)} ${kb(after).padStart(10)} ${`${nf(before / after, 1)}×`.padStart(9)}`);
const head = (title) => console.log(`\n${title}\n  ${''.padEnd(52)} ${'alt'.padStart(10)} ${'neu'.padStart(10)} ${'Faktor'.padStart(9)}`);
const gz = (s) => gzipSync(s).length;

async function insertOld(db, rows) {
  await db.query(`insert into public.open_prices (id, product_code, product_name, brand, quantity, chain, price_cents, discounted, observed_on)
    select id, product_code, product_name, brand, quantity, chain, price_cents, discounted, observed_on
    from jsonb_to_recordset($1::jsonb) as x (id bigint, product_code text, product_name text, brand text, quantity text, chain text, price_cents int, discounted boolean, observed_on date)`, [JSON.stringify(rows)]);
}
const ingest = (db, rows) => value(db, 'select public.ingest_open_prices($1::jsonb)', [JSON.stringify(rows)]);
/** So liest die bisherige App: diese Spalten, alle Zeilen der letzten 30 Tage. */
const oldAnswer = (rows) => JSON.stringify(rows.map(({ product_name, brand, quantity, chain, price_cents, discounted, observed_on }) =>
  ({ product_name, brand, quantity, chain, price_cents, discounted, observed_on })));
async function newAnswer(db) {
  const full = await value(db, 'select public.current_prices()::text');
  const same = await value(db, `select public.current_prices($1)::text`, [JSON.parse(full).v]);
  return { full, same };
}

const started = Date.now();
const today = new Date();
const dayAgo = (n) => new Date(today - n * 86_400_000).toISOString().slice(0, 10);

// ── 1. Echte Daten ───────────────────────────────────────────────────────────
if (process.argv[2]) {
  const file = JSON.parse(readFileSync(process.argv[2], 'utf8'));
  const rows = file.prices.map(([id, p, c, cents, disc, day]) => {
    const [ean, name, brand, quantity] = file.products[p];
    return { id, product_code: ean, product_name: name, brand, quantity, chain: file.chains[c], price_cents: cents, discounted: disc === 1, observed_on: day };
  });
  const recent = rows.filter((r) => r.observed_on >= dayAgo(30));

  const old30 = await open(false);
  await insertOld(old30, recent);
  const size30 = sum(await sizes(old30, ['public.open_prices']));
  await old30.close();
  const old180 = await open(false);
  await insertOld(old180, rows);
  const size180 = sum(await sizes(old180, ['public.open_prices']));
  await old180.close();

  const db = await open(true);
  const result = await ingest(db, rows);
  const compact = await sizes(db, OPEN_DATA);
  const raw = sum(await sizes(db, ['public.open_prices']));
  const { full, same } = await newAnswer(db);
  const p = JSON.parse(full).p;
  console.log(`Echte Daten: ${rows.length} Beobachtungen in 180 Tagen (${recent.length} in 30), daraus ${p.length} Produkte und ${result.added} aktuelle Preise`);
  head('Speicher, echte Daten');
  line('heute: 30 Tage roh | neu: 180 Tage gebündelt + 30 roh', size30, sum(compact) + raw);
  line('gleicher Inhalt: 180 Tage roh | gebündelt + 30 roh', size180, sum(compact) + raw);
  line('nur Rohpreise 30 Tage (zwei Indizes weg)', size30, raw);
  console.log('  neu im Einzelnen:', Object.entries(compact).map(([t, b]) => `${t.slice(10)} ${kb(b)}`).join(', '));
  const o30 = oldAnswer(recent);
  const o180 = oldAnswer(rows);
  head('Übertragung je App-Start, echte Daten (ohne HTTP-Kopf)');
  line(`30 Tage roh | volle Antwort 180 Tage (JSON)`, o30.length, Buffer.byteLength(full));
  line(`30 Tage roh | volle Antwort 180 Tage (gzip)`, gz(o30), gz(full));
  line(`gleicher Inhalt: 180 Tage roh | voll (gzip)`, gz(o180), gz(full));
  line(`30 Tage roh | „same“ (JSON)`, o30.length, same.length);
  line(`30 Tage roh | „same“ (gzip)`, gz(o30), gz(same));
  for (const starts of [1, 3, 10]) {
    line(`je Nutzer und Monat, ${starts} Starts am Tag, täglich neu (gzip)`, 30 * starts * gz(o30), 30 * (gz(full) + (starts - 1) * gz(same)));
  }
  await db.close();
}

// ── 2. Modell: 5.000 Produkte × 8 Ketten ────────────────────────────────────
const PRODUCTS = 5000;
const CHAINS = ['aldi_nord', 'aldi_sued', 'edeka', 'kaufland', 'lidl', 'netto', 'penny', 'rewe'];
const RATE = 0.01; // Anteil der Preise, die sich an einem Tag ändern (rund 3 bis 4 Änderungen im Jahr)
let seed = 1;
const rnd = () => ((seed = (seed * 48271) % 2147483647) / 2147483647);
const WORDS = 'Bio Vollmilch Joghurt Natur Schokolade Butter Käse Scheiben Apfel Saft Nudeln Tomaten Bohnen Kaffee Müsli Honig Brot Dinkel Hafer Creme'.split(' ');
const products = Array.from({ length: PRODUCTS }, (_, i) => ({
  product_code: String(4000000000000 + i * 7919),
  product_name: `${WORDS[Math.floor(rnd() * 20)]} ${WORDS[Math.floor(rnd() * 20)]} ${WORDS[Math.floor(rnd() * 20)]} ${i}`,
  brand: `Marke ${i % 400}`,
  quantity: `${50 * (1 + (i % 20))} g`,
}));
const model = [];
for (const [i, p] of products.entries()) {
  for (const [c, chain] of CHAINS.entries()) {
    model.push({ id: i * 8 + c + 1, ...p, chain, price_cents: 50 + Math.floor(rnd() * 900), discounted: false, observed_on: dayAgo(Math.floor(rnd() * 28)) });
  }
}

const old = await open(false);
for (let i = 0; i < model.length; i += 10_000) await insertOld(old, model.slice(i, i + 10_000));
const oldNow = sum(await sizes(old, ['public.open_prices']));
await old.close();
const perRow = oldNow / model.length;

const db = await open(true);
let t = Date.now();
await ingest(db, model);
const firstMs = Date.now() - t;
// Sieben Tage echter Betrieb über die Einspiel-Funktion (mit täglichem VACUUM)
for (let d = 0; d < 7; d++) {
  for (const r of model) if (rnd() < RATE) r.price_cents += 10;
  await ingest(db, model);
  await db.exec('vacuum');
}
t = Date.now();
await ingest(db, model);
const sameMs = Date.now() - t;
const state = OPEN_DATA.filter((x) => !x.endsWith('price_history'));
const newNow = sum(await sizes(db, state));
const { full, same } = await newAnswer(db);

// Verlauf: Änderungen Tag für Tag, wie im Betrieb
await db.exec('truncate open_data.price_history');
const history = {};
let from = 730;
for (const years of [1, 2]) {
  const until = 730 - years * 365;
  await db.query(`insert into open_data.price_history (product_id, chain_id, price_cents, changed_on)
    select p.product_id, p.chain_id, p.price_cents, current_date - g.d
    from generate_series($1::int, $2::int, -1) g(d), lateral (
      select * from open_data.current_prices c where (hashint8(c.product_id::bigint * 8 + c.chain_id + g.d * 1000003::bigint) & 1023) < $3::float * 1024) p
    order by g.d desc`, [from, until + 1, RATE]);
  from = until;
  history[years] = { bytes: sum(await sizes(db, ['open_data.price_history'])), rows: Number(await value(db, 'select count(*) from open_data.price_history')) };
}

console.log(`\nModell: ${nf(PRODUCTS)} Produkte × ${CHAINS.length} Ketten = ${nf(model.length)} Preise, ${RATE * 100} % Änderungen am Tag`);
console.log(`  altes Format: ${nf(perRow)} Byte je Zeile, Einspielen neu: erstes Mal ${nf(firstMs)} ms, unverändert ${nf(sameMs)} ms (PGlite)`);
head('Speicher, Modell');
line('nur aktueller Stand', oldNow, newNow);
for (const y of [1, 2]) {
  // Alt gab es keinen Verlauf. Vergleich: jede Woche bzw. jeden Tag alle Preise als Zeile
  line(`mit Verlauf ${y} Jahr${y > 1 ? 'e' : ''} (alt: wöchentlicher Vollstand, gerechnet)`, perRow * model.length * 52 * y, newNow + history[y].bytes);
  line(`mit Verlauf ${y} Jahr${y > 1 ? 'e' : ''} (alt: täglicher Vollstand, gerechnet)`, perRow * model.length * 365 * y, newNow + history[y].bytes);
  // Fairer Gegenspieler: auch im alten Format nur Änderungen schreiben
  line(`mit Verlauf ${y} Jahr${y > 1 ? 'e' : ''} (alt: auch nur Änderungen, gerechnet)`, perRow * (model.length + history[y].rows), newNow + history[y].bytes);
}
const oldFull = oldAnswer(model);
head('Übertragung je App-Start, Modell (ohne HTTP-Kopf)');
line('alle Zeilen | volle Antwort (JSON)', Buffer.byteLength(oldFull), Buffer.byteLength(full));
line('alle Zeilen | volle Antwort (gzip)', gz(oldFull), gz(full));
line('alle Zeilen | „same“ (gzip)', gz(oldFull), gz(same));
await db.close();
console.log(`\nLaufzeit ${nf((Date.now() - started) / 1000, 1)} s`);
