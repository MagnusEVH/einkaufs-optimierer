// supabase/functions/kettenangebote/index.ts
//
// Holt die Prospekt-Angebote ganzer Ketten aus der PrijsProfeet-API
// (https://www.prijsprofeet.de/en/api) und legt sie in public.chain_offers ab.
//
//   { mode: "sync" }   (GitHub Action jeden Morgen, ohne Konto)
//     Nach einem erfolgreichen Lauf 20 Stunden Ruhe. Nach einem Fehler neuer
//     Versuch frühestens nach 30 Minuten (nur die fehlenden Ketten), höchstens
//     3 Fehlversuche in 20 h. Darum braucht der Anstoß kein Geheimnis.
//
// Ketten: ohne Key nur ALDI Süd. Mit dem kostenlosen Key (Secret
// PRIJSPROFEET_API_KEY, Edge Functions → Secrets) zusätzlich ALDI Nord,
// Penny, Netto (Nord) und Denns.
//
// Bedingungen des Gratis-Plans (kommerziell erlaubt): Link "PrijsProfeet"
// überall, wo die Daten erscheinen; höchstens 24 h zwischenspeichern; kein
// Weiterverkauf, kein Durchkrabbeln einzelner Produkte (wir nutzen nur die
// Listen-Abfrage); Key nur auf dem Server.
//
// Bereitstellen mit "Verify JWT" AUS (Anstoß mit dem öffentlichen Key).

import { createClient, type SupabaseClient } from 'npm:@supabase/supabase-js@2';

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};
const API = 'https://www.prijsprofeet.de/api/v1/products';
// Bitte von PrijsProfeet: eigener User-Agent mit Kontaktmöglichkeit
const UA = 'Einkaufsoptimierer/1.0 (+https://github.com/MagnusEVH/einkaufs-optimierer)';
export const FREE_RETAILERS = ['aldi_sued'];
export const KEY_RETAILERS = ['aldi_nord', 'penny', 'netto_de', 'denns'];
const PAGE_SIZE = 100;
const MAX_PAGES = 30; // Sicherung: höchstens 3.000 Angebote je Kette
const RUN_GAP_HOURS = 20; // nach einem erfolgreichen Lauf
const RETRY_MINUTES = 30; // nach einem Fehler oder unfertigen Lauf
const MAX_FAILS = 3; // Fehlversuche in 20 h
const MAX_RUNS = 6; // Läufe in 20 h, auch unfertige ohne Fehler
const TIMEOUT_MS = 15_000;
const BUDGET_MS = 75_000; // danach kein neuer Abruf (Grenze der Plattform: 150 s)
// Ohne Key 30 Abrufe/min je IP, mit Key 150/min: Pause zwischen den Seiten
const PAUSE_MS_FREE = 2_500;
const PAUSE_MS_KEY = 600;

type Product = {
  product_id?: string;
  name?: string;
  brand?: string | null;
  quantity?: string | null;
  price?: number | null;
  original_price?: number | null;
  unit_price?: number | null;
  unit?: string | null;
  unified_category?: string | null;
  valid_from?: string | null;
  valid_until?: string | null;
  product_url?: string | null;
  image_url?: string | null;
  is_promotional?: boolean;
};

/** Server-Schlüssel: neue Projekte haben SUPABASE_SECRET_KEYS (JSON), ältere den service_role-Key. */
function serverKey(): string {
  try {
    const keys = JSON.parse(Deno.env.get('SUPABASE_SECRET_KEYS') ?? '{}');
    const k = keys.default ?? Object.values(keys)[0];
    if (typeof k === 'string' && k) return k;
  } catch (_) {
    // weiter mit dem alten Schlüssel
  }
  const legacy = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!legacy) throw new Error('Kein Server-Schlüssel in der Umgebung');
  return legacy;
}

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: { ...CORS, 'Content-Type': 'application/json' } });
}

const cents = (v: unknown) => (typeof v === 'number' && Number.isFinite(v) && v >= 0 ? Math.round(v * 100) : null);
const text = (v: unknown, max: number) => (typeof v === 'string' && v.trim() ? v.trim().slice(0, max) : null);
const day = (v: unknown) => (typeof v === 'string' && /^\d{4}-\d{2}-\d{2}/.test(v) ? v.slice(0, 10) : null);
const url = (v: unknown) => {
  const s = text(v, 500);
  return s && /^https:\/\//.test(s) ? s : null;
};

/** Eine Zeile für chain_offers, oder null wenn unbrauchbar/abgelaufen. */
export function toRow(p: Product, retailer: string, today: string) {
  const id = text(p.product_id, 200);
  const name = text(p.name, 300);
  if (!id || !name || p.is_promotional === false) return null;
  const until = day(p.valid_until);
  if (until && until < today) return null;
  return {
    id,
    retailer,
    name,
    brand: text(p.brand, 120),
    quantity: text(p.quantity, 60),
    price_cents: cents(p.price),
    original_price_cents: cents(p.original_price),
    unit_price_cents: cents(p.unit_price),
    unit: text(p.unit, 20),
    category: text(p.unified_category, 60),
    valid_from: day(p.valid_from),
    valid_until: until,
    product_url: url(p.product_url),
    image_url: url(p.image_url),
    source: 'prijsprofeet',
  };
}

const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

async function fetchRetailer(retailer: string, apiKey: string | null, pause: number, deadline: number) {
  const items: Product[] = [];
  for (let page = 1; page <= MAX_PAGES; page++) {
    if (page > 1 && pause > 0) await sleep(pause);
    if (page > 1 && Date.now() > deadline) throw new Error(`${retailer}: time budget`);
    const headers: Record<string, string> = { 'User-Agent': UA, Accept: 'application/json' };
    if (apiKey) headers['X-API-Key'] = apiKey;
    const res = await fetch(`${API}?retailer=${retailer}&page=${page}&page_size=${PAGE_SIZE}`, {
      headers,
      signal: AbortSignal.timeout(TIMEOUT_MS),
    });
    if (!res.ok) throw new Error(`${retailer}: HTTP ${res.status}`);
    const data = await res.json();
    if (!Array.isArray(data?.products)) throw new Error(`${retailer}: unknown format`);
    const products: Product[] = data.products;
    items.push(...products);
    const total = typeof data?.total === 'number' ? data.total : 0;
    if (products.length < PAGE_SIZE || items.length >= total) break;
  }
  return items;
}

type Run = { id: number; at: string; note: string | null; counts: Record<string, number> | null };

/**
 * Darf jetzt ein Lauf starten? note = null heißt Erfolg, "weiter: …" heißt
 * ohne Fehler, aber noch nicht fertig, alles andere Fehler (auch "running":
 * abgebrochen). Gleiche Regel in allen drei Preisfunktionen.
 */
export function skipReason(runs: Run[], now: Date): string | null {
  if (runs.some((r) => r.note === null)) return 'ran recently';
  if (runs.some((r) => now.getTime() - Date.parse(r.at) < RETRY_MINUTES * 60_000)) return 'retry later';
  if (runs.filter((r) => !r.note!.startsWith('weiter: ')).length >= MAX_FAILS) return 'too many failures';
  if (runs.length >= MAX_RUNS) return 'too many runs';
  return null;
}

/** Lauf eintragen, danach noch einmal prüfen (zwei Anstöße gleichzeitig). */
async function claimRun(db: SupabaseClient, now: Date): Promise<{ id: number; earlier: Run[] } | { skip: string }> {
  const since = new Date(now.getTime() - RUN_GAP_HOURS * 3600_000).toISOString();
  const recent = async () => {
    const { data, error } = await db.from('chain_offer_runs').select('id, at, note, counts').gte('at', since);
    if (error) throw new Error('run log not readable');
    return (data ?? []) as Run[];
  };
  const earlier = await recent();
  const reason = skipReason(earlier, now);
  if (reason) return { skip: reason };
  const { data, error } = await db.from('chain_offer_runs').insert({ at: now.toISOString(), note: 'running' }).select('id').single();
  if (error || !data) throw new Error('run log not writable');
  const raced = skipReason((await recent()).filter((r) => r.id < data.id), now);
  if (!raced) return { id: data.id, earlier };
  await db.from('chain_offer_runs').delete().eq('id', data.id);
  return { skip: raced };
}

async function sync(db: SupabaseClient, now: Date, pauseOverride?: number) {
  // Bedingung PrijsProfeet: höchstens 24 h zwischenspeichern, auch wenn der
  // Lauf übersprungen wird oder scheitert
  const stale = new Date(now.getTime() - 24 * 3600_000).toISOString();
  const cleaned = await db.from('chain_offers').delete().lt('fetched_at', stale);

  const run = await claimRun(db, now);
  if ('skip' in run) return json({ skipped: true, reason: run.skip });

  const deadline = Date.now() + BUDGET_MS;
  const apiKey = Deno.env.get('PRIJSPROFEET_API_KEY') || null;
  // Wiederholung: Ketten, die in diesem Zeitraum schon geklappt haben, auslassen
  const finished = new Set(run.earlier.flatMap((r) => Object.keys(r.counts ?? {})));
  const retailers = (apiKey ? [...FREE_RETAILERS, ...KEY_RETAILERS] : FREE_RETAILERS).filter((r) => !finished.has(r));
  const pause = pauseOverride ?? (apiKey ? PAUSE_MS_KEY : PAUSE_MS_FREE);
  const today = now.toISOString().slice(0, 10);
  const counts: Record<string, number> = {};
  const problems: string[] = cleaned.error ? ['cleanup failed'] : [];
  const remaining: string[] = [];

  for (const retailer of retailers) {
    if (Date.now() > deadline) {
      remaining.push(retailer);
      continue;
    }
    try {
      const rows = (await fetchRetailer(retailer, apiKey, pause, deadline))
        .map((p) => toRow(p, retailer, today))
        .filter((r): r is NonNullable<typeof r> => r !== null);
      // doppelte IDs (gleiche Aktion auf mehreren Seiten) nur einmal
      const unique = [...new Map(rows.map((r) => [r.id, { ...r, fetched_at: now.toISOString() }])).values()];
      // Erst schreiben, dann Veraltetes dieser Kette löschen: Bei Fehlern bleibt
      // der alte Stand stehen und verschwindet nach 24 h (Policy + Aufräumen)
      for (let i = 0; i < unique.length; i += 500) {
        const up = await db.from('chain_offers').upsert(unique.slice(i, i + 500), { onConflict: 'id' });
        if (up.error) throw new Error(`${retailer}: upsert failed`);
      }
      if (unique.length) {
        const del = await db.from('chain_offers').delete().eq('retailer', retailer).lt('fetched_at', now.toISOString());
        if (del.error) throw new Error(`${retailer}: delete failed`);
      }
      counts[retailer] = unique.length;
    } catch (e) {
      problems.push(e instanceof Error ? e.message : `${retailer}: error`);
    }
  }

  const note = problems.join('; ').slice(0, 300) || (remaining.length ? `weiter: ${remaining.join(', ')}` : null);
  const logged = await db.from('chain_offer_runs').update({ counts, note }).eq('id', run.id);
  if (logged.error) problems.push('run log not writable');
  return json({ counts, problems, remaining, keyed: Boolean(apiKey) });
}

export async function handle(req: Request, opts: { now?: Date; pause?: number } = {}) {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS });
  if (req.method !== 'POST') return json({ error: 'POST only' }, 405);
  try {
    const parsed = await req.json().catch(() => null);
    const body = parsed && typeof parsed === 'object' ? parsed : {};
    if (body.mode !== 'sync') return json({ error: 'unknown mode' }, 400);
    const db = createClient(Deno.env.get('SUPABASE_URL')!, serverKey(), { auth: { persistSession: false } });
    return await sync(db, opts.now ?? new Date(), opts.pause);
  } catch (e) {
    console.error('kettenangebote', e instanceof Error ? e.name : 'error');
    return json({ error: 'internal error' }, 500);
  }
}

Deno.serve((req) => handle(req));
