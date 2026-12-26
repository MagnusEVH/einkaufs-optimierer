// supabase/functions/offene-preise/index.ts
//
// Spielt die Tagesdatei mit offenen Preisen ein (Open Prices von Open Food
// Facts, Lizenz ODbL, Deutschland, letzte 180 Tage). Die Datei baut die GitHub
// Action aus dem offiziellen Tages-Dump (tools/offene-preise) und legt sie auf
// den Branch preisdaten. Die Schnittstelle von Open Prices wird nicht benutzt
// (robots.txt sperrt /api/).
//
//   { mode: "sync" }   (GitHub Action jeden Morgen, ohne Konto)
//     Nach einem erfolgreichen Lauf 20 Stunden Ruhe. Nach einem Fehler neuer
//     Versuch frühestens nach 30 Minuten, höchstens 3 Fehlversuche in 20 h.
//     Darum braucht der Anstoß kein Geheimnis. Aus der Anfrage wird nichts
//     übernommen, die Adresse der Datei steht fest im Code.
//
// Geschrieben wird über public.ingest_open_prices (Migration 20261227000002).
// Fehlt sie noch, werden wie früher nur die 30 Tage in open_prices ersetzt.
// Bereitstellen mit "Verify JWT" AUS.

import { createClient, type SupabaseClient } from 'npm:@supabase/supabase-js@2';

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};
export const FILE_URL = 'https://raw.githubusercontent.com/MagnusEVH/einkaufs-optimierer/preisdaten/offene-preise.json';
const TIMEOUT_MS = 40_000;
const MAX_BYTES = 8_000_000; // Dezember 2026: rund 0,3 MB
const MAX_PRICES = 60_000;
const MIN_PRICES = 500;
const DROP_LIMIT = 0.7; // weniger als 70 % des letzten Laufs = Problem
const DROP_DAYS = 7; // so lange wird verglichen, danach gilt die neue Menge
const STALE_DAYS = 21; // jüngster Preis älter = Datei wird nicht mehr erneuert
const LEGACY_DAYS = 30;

const RUN_GAP_HOURS = 20;
const RETRY_MINUTES = 30;
const MAX_FAILS = 3;

function serverKey(): string {
  try {
    const keys = JSON.parse(Deno.env.get('SUPABASE_SECRET_KEYS') ?? '{}');
    const k = keys.default ?? Object.values(keys)[0];
    if (typeof k === 'string' && k) return k;
  } catch (_) {
    // weiter mit dem alten Schlüssel
  }
  return Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
}

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: { ...CORS, 'Content-Type': 'application/json' } });
}

const isoDay = (d: Date) => d.toISOString().slice(0, 10);
const daysBefore = (d: Date, n: number) => new Date(d.getTime() - n * 86_400_000);

type Run = { id: number; at: string; note: string | null };

/**
 * Darf jetzt ein Lauf starten? note = null heißt Erfolg, alles andere Fehler
 * (auch "running": abgebrochen). Gleiche Regel in kettenangebote und
 * angebotsmelder.
 */
export function skipReason(runs: Run[], now: Date): string | null {
  if (runs.some((r) => r.note === null)) return 'ran recently';
  if (runs.some((r) => now.getTime() - Date.parse(r.at) < RETRY_MINUTES * 60_000)) return 'retry later';
  if (runs.length >= MAX_FAILS) return 'too many failures';
  return null;
}

/** Lauf eintragen, danach noch einmal prüfen (zwei Anstöße gleichzeitig). */
async function claimRun(db: SupabaseClient, now: Date): Promise<{ id: number } | { skip: string }> {
  const since = new Date(now.getTime() - RUN_GAP_HOURS * 3_600_000).toISOString();
  const recent = async () => {
    const { data, error } = await db.from('open_price_runs').select('id, at, note').gte('at', since);
    if (error) throw new Error('run log not readable');
    return (data ?? []) as Run[];
  };
  const reason = skipReason(await recent(), now);
  if (reason) return { skip: reason };
  const { data, error } = await db.from('open_price_runs').insert({ at: now.toISOString(), note: 'running' }).select('id').single();
  if (error || !data) throw new Error('run log not writable');
  const raced = skipReason((await recent()).filter((r) => r.id < data.id), now);
  if (!raced) return { id: data.id };
  await db.from('open_price_runs').delete().eq('id', data.id);
  return { skip: raced };
}

class Problem extends Error {}

/** Holt die Datei, bricht über MAX_BYTES ab. */
async function download(): Promise<unknown> {
  let body = '';
  try {
    const res = await fetch(FILE_URL, { redirect: 'error', signal: AbortSignal.timeout(TIMEOUT_MS) });
    if (!res.ok) throw new Problem(`file: HTTP ${res.status}`);
    const decoder = new TextDecoder();
    let size = 0;
    const reader = res.body!.getReader();
    for (;;) {
      const { done, value } = await reader.read();
      if (done) break;
      size += value.byteLength;
      if (size > MAX_BYTES) {
        await reader.cancel();
        throw new Problem('file: too large');
      }
      body += decoder.decode(value, { stream: true });
    }
    body += decoder.decode();
  } catch (e) {
    throw e instanceof Problem ? e : new Problem('file: fetch failed');
  }
  try {
    return JSON.parse(body);
  } catch (_) {
    throw new Problem('file: no JSON');
  }
}

const optional = (v: unknown, max: number) => v === null || (typeof v === 'string' && v.length > 0 && [...v].length <= max);

/** Datei prüfen und in Zeilen auflösen. Wirft Problem, wenn etwas nicht stimmt. */
export function toRows(file: unknown, now: Date) {
  const f = (file && typeof file === 'object' ? file : {}) as Record<string, unknown>;
  const { chains, products, prices } = f;
  if (f.format !== 1 || !Array.isArray(chains) || !Array.isArray(products) || !Array.isArray(prices)) throw new Problem('file: unknown format');
  if (prices.length > MAX_PRICES) throw new Problem('file: too many prices');
  const until = isoDay(daysBefore(now, -1));
  const rows = [];
  for (const price of prices) {
    if (!Array.isArray(price)) continue;
    const [id, p, c, cents, discounted, day] = price;
    const product = products[p];
    const chain = chains[c];
    if (!Array.isArray(product)) continue;
    const [ean, name, brand, quantity] = product;
    if (!Number.isSafeInteger(id) || !Number.isInteger(cents) || cents < 1 || cents > 100_000) continue;
    if (typeof chain !== 'string' || !/^[a-z_]{2,30}$/.test(chain)) continue;
    if (typeof ean !== 'string' || !/^[0-9]{6,14}$/.test(ean)) continue;
    if (typeof day !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(day) || Number.isNaN(Date.parse(day)) || day > until) continue;
    if (name === null || !optional(name, 200) || !optional(brand, 100) || !optional(quantity, 40)) continue;
    rows.push({
      id, product_code: ean, product_name: name, brand, quantity, chain,
      price_cents: cents, discounted: discounted === 1, observed_on: day,
    });
  }
  if (rows.length < prices.length * 0.99) throw new Problem('file: too many invalid prices');
  if (rows.length < MIN_PRICES) throw new Problem('file: too few prices');
  const newest = rows.reduce((m, r) => (r.observed_on > m ? r.observed_on : m), '');
  if (newest < isoDay(daysBefore(now, STALE_DAYS))) throw new Problem('file: outdated');
  return rows;
}

type Row = ReturnType<typeof toRows>[number];

/** Datenbank ohne ingest_open_prices: 30 Tage in open_prices, erst schreiben, dann Altes löschen. */
async function storeLegacy(db: SupabaseClient, rows: Row[], now: Date) {
  const since = isoDay(daysBefore(now, LEGACY_DAYS));
  const list = rows.filter((r) => r.observed_on >= since).map((r) => ({ ...r, fetched_at: now.toISOString() }));
  if (!list.length) throw new Problem('no recent prices');
  for (let i = 0; i < list.length; i += 500) {
    const { error } = await db.from('open_prices').upsert(list.slice(i, i + 500), { onConflict: 'id' });
    if (error) throw new Problem('upsert failed');
  }
  const { error } = await db.from('open_prices').delete().lt('fetched_at', now.toISOString());
  if (error) throw new Problem('delete failed');
  return { stored: list.length, legacy: true };
}

async function store(db: SupabaseClient, rows: Row[], now: Date) {
  const { data: last, error: lastError } = await db.from('open_price_runs').select('stored')
    .is('note', null).gte('at', daysBefore(now, DROP_DAYS).toISOString()).order('id', { ascending: false }).limit(1);
  if (lastError) throw new Problem('run log not readable');
  const before = last?.[0]?.stored ?? 0;
  if (rows.length < before * DROP_LIMIT) throw new Problem(`file: only ${rows.length} prices, before ${before}`);

  const { data, error } = await db.rpc('ingest_open_prices', { p_rows: rows });
  // PGRST202 / 42883: Funktion gibt es (noch) nicht
  if (error?.code === 'PGRST202' || error?.code === '42883') return await storeLegacy(db, rows, now);
  if (error) throw new Problem(`ingest failed (${error.code ?? '?'})`);
  return { stored: rows.length, result: data };
}

async function sync(db: SupabaseClient, now: Date) {
  const run = await claimRun(db, now);
  if ('skip' in run) return json({ skipped: true, reason: run.skip });
  let out: Record<string, unknown> & { stored: number } = { stored: 0 };
  let problem: string | null = null;
  try {
    out = await store(db, toRows(await download(), now), now);
  } catch (e) {
    problem = e instanceof Problem ? e.message : 'internal error';
  }
  const { error } = await db.from('open_price_runs').update({ stored: out.stored, note: problem }).eq('id', run.id);
  if (error) problem ??= 'run log not writable';
  return json({ ...out, problem });
}

export async function handle(req: Request, opts: { now?: Date } = {}) {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS });
  if (req.method !== 'POST') return json({ error: 'POST only' }, 405);
  try {
    const parsed = await req.json().catch(() => null);
    if (!parsed || typeof parsed !== 'object' || (parsed as Record<string, unknown>).mode !== 'sync') return json({ error: 'unknown mode' }, 400);
    const db = createClient(Deno.env.get('SUPABASE_URL')!, serverKey(), { auth: { persistSession: false } });
    return await sync(db, opts.now ?? new Date());
  } catch (e) {
    console.error('offene-preise', e instanceof Error ? e.name : 'error');
    return json({ error: 'internal error' }, 500);
  }
}

Deno.serve((req) => handle(req));
