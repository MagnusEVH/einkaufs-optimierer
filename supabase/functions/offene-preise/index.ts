// supabase/functions/offene-preise/index.ts
//
// Holt die Preise der letzten 30 Tage in Deutschland aus Open Prices
// (https://prices.openfoodfacts.org, Open Food Facts, Lizenz ODbL) und legt sie
// in public.open_prices ab. Nur Preise mit EAN, in Euro, bei einer bekannten
// Kette (OSM-Marke des Ladens).
//
//   { mode: "sync" }   (GitHub Action jeden Morgen, ohne Konto)
//     Läuft höchstens einmal in 20 Stunden; jeder weitere Aufruf tut nichts.
//
// Höflich abrufen: eigener User-Agent, Pause zwischen den Seiten, höchstens
// 20 Seiten à 100. Bereitstellen mit "Verify JWT" AUS.

import { createClient, type SupabaseClient } from 'npm:@supabase/supabase-js@2';

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};
const API = 'https://prices.openfoodfacts.org/api/v1/prices';
const UA = 'Einkaufsoptimierer/1.0 (+https://github.com/MagnusEVH/einkaufs-optimierer)';
const DAYS = 30;
const PAGE_SIZE = 100;
const MAX_PAGES = 20;
const SYNC_GAP_HOURS = 20;
const TIMEOUT_MS = 15_000;
const PAUSE_MS = 1_000;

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

const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));
const isoDay = (d: Date) => d.toISOString().slice(0, 10);
const text = (v: unknown, max: number) => (typeof v === 'string' && v.trim() ? v.trim().slice(0, max) : null);

/** OSM-Marke/-Name des Ladens → unsere Kettenkennung, sonst null. */
export function chainOf(brand: unknown, name?: unknown): string | null {
  const s = `${typeof brand === 'string' ? brand : ''} ${typeof name === 'string' ? name : ''}`
    .toLowerCase()
    .replace(/ü/g, 'ue')
    .replace(/ä/g, 'ae')
    .replace(/ö/g, 'oe');
  if (/\baldi\s*(sued|süd)/.test(s)) return 'aldi_sued';
  if (/\baldi\s*nord/.test(s)) return 'aldi_nord';
  if (/\blidl\b/.test(s)) return 'lidl';
  if (/\brewe\b/.test(s)) return 'rewe';
  if (/\bedeka\b|\bmarktkauf\b/.test(s)) return 'edeka';
  if (/\bkaufland\b/.test(s)) return 'kaufland';
  if (/\bpenny\b/.test(s)) return 'penny';
  if (/\bnetto\b/.test(s)) return 'netto';
  if (/\bnorma\b/.test(s)) return 'norma';
  if (/\bglobus\b/.test(s)) return 'globus';
  if (/\brossmann\b/.test(s)) return 'rossmann';
  if (/\bmueller\b/.test(s)) return 'mueller';
  if (/(^|\s)dm(\s|-|$)/.test(s)) return 'dm';
  if (/\bdenn'?s\b|\balnatura\b|\bbio company\b|\bbasic\b/.test(s)) return 'bio';
  return null;
}

/** Eine Zeile aus Open Prices → Tabellenzeile, oder null. */
export function toRow(p: Record<string, unknown>, since: string) {
  const id = p.id;
  const code = typeof p.product_code === 'string' ? p.product_code.trim() : '';
  if (typeof id !== 'number' || !Number.isInteger(id) || !/^[0-9]{6,14}$/.test(code)) return null;
  if (p.currency !== 'EUR' && p.currency != null) return null;
  const price = typeof p.price === 'number' && Number.isFinite(p.price) ? Math.round(p.price * 100) : null;
  if (price == null || price < 1 || price > 100_000) return null;
  const day = typeof p.date === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(p.date) ? p.date : null;
  if (!day || day < since) return null;
  const loc = (p.location && typeof p.location === 'object' ? p.location : {}) as Record<string, unknown>;
  if (loc.osm_address_country_code != null && loc.osm_address_country_code !== 'DE') return null;
  const chain = chainOf(loc.osm_brand, loc.osm_name);
  if (!chain) return null;
  const prod = (p.product && typeof p.product === 'object' ? p.product : {}) as Record<string, unknown>;
  const qty = prod.product_quantity;
  const unit = text(prod.product_quantity_unit, 10);
  const postcode = typeof loc.osm_address_postcode === 'string' && /^[0-9]{5}$/.test(loc.osm_address_postcode) ? loc.osm_address_postcode : null;
  return {
    id,
    product_code: code,
    product_name: text(prod.product_name, 200) ?? text(p.product_name, 200),
    brand: text(prod.brands, 100),
    quantity: typeof qty === 'number' && qty > 0 ? `${qty} ${unit ?? ''}`.trim().slice(0, 40) : null,
    chain,
    postcode,
    price_cents: price,
    discounted: p.price_is_discounted === true,
    observed_on: day,
  };
}

async function sync(db: SupabaseClient, now: Date, pause: number) {
  const gapStart = new Date(now.getTime() - SYNC_GAP_HOURS * 3_600_000).toISOString();
  const { count } = await db.from('open_price_runs').select('id', { count: 'exact', head: true }).gte('at', gapStart);
  if ((count ?? 0) > 0) return json({ skipped: true, reason: 'ran recently' });
  const { data: run } = await db.from('open_price_runs').insert({ note: 'running' }).select('id').single();

  const since = isoDay(new Date(now.getTime() - DAYS * 86_400_000));
  const rows = new Map<number, ReturnType<typeof toRow>>();
  let problem: string | null = null;
  for (let page = 1; page <= MAX_PAGES; page++) {
    const url = `${API}?location__osm_address_country_code=DE&date__gte=${since}&size=${PAGE_SIZE}&page=${page}&order_by=-date`;
    let body: { items?: unknown[]; pages?: number } | null = null;
    try {
      const res = await fetch(url, { headers: { 'User-Agent': UA, Accept: 'application/json' }, signal: AbortSignal.timeout(TIMEOUT_MS) });
      if (!res.ok) {
        problem = `HTTP ${res.status}`;
        break;
      }
      body = await res.json();
    } catch (_) {
      problem = 'fetch failed';
      break;
    }
    for (const item of body?.items ?? []) {
      const r = item && typeof item === 'object' ? toRow(item as Record<string, unknown>, since) : null;
      if (r) rows.set(r.id, r);
    }
    if (!body?.items?.length || page >= (body.pages ?? 0)) break;
    if (pause) await sleep(pause);
  }

  let stored = 0;
  // Nur bei vollständigem Abruf ersetzen; sonst bleibt der alte Stand
  if (!problem) {
    const list = [...rows.values()].map((r) => ({ ...r, fetched_at: now.toISOString() }));
    const { error } = await db.from('open_prices').delete().gte('id', 0);
    if (error) problem = 'delete failed';
    for (let i = 0; !problem && i < list.length; i += 500) {
      const { error: e } = await db.from('open_prices').insert(list.slice(i, i + 500));
      if (e) problem = 'insert failed';
      else stored += Math.min(500, list.length - i);
    }
  }
  if (run?.id) await db.from('open_price_runs').update({ stored, note: problem }).eq('id', run.id);
  return json({ stored, problem });
}

export async function handle(req: Request, opts: { now?: Date; pause?: number } = {}) {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS });
  if (req.method !== 'POST') return json({ error: 'POST only' }, 405);
  try {
    const parsed = await req.json().catch(() => null);
    if (!parsed || typeof parsed !== 'object' || (parsed as Record<string, unknown>).mode !== 'sync') return json({ error: 'unknown mode' }, 400);
    const db = createClient(Deno.env.get('SUPABASE_URL')!, serverKey(), { auth: { persistSession: false } });
    return await sync(db, opts.now ?? new Date(), opts.pause ?? PAUSE_MS);
  } catch (e) {
    console.error('offene-preise', e instanceof Error ? e.name : 'error');
    return json({ error: 'internal error' }, 500);
  }
}

Deno.serve((req) => handle(req));
