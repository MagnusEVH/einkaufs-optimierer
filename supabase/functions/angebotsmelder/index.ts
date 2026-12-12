// supabase/functions/angebotsmelder/index.ts
//
// Angebotsmelder: fragt marktguru ab (inoffizielle Schnittstelle, bewusste
// Entscheidung von Magnus am 28.11.2026, AGB-Risiko). Zwei Arten:
//
//   { mode: "search", q: "monster", zip: "55411" }   (nur mit Konto)
//     Suche für die App: Treffer gruppiert nach Marke + Produkt, damit man das
//     Richtige merkt. Speichert die gefundenen Angebote gleich als Treffer.
//     Höchstens 30 Suchen pro Stunde und Konto.
//
//   { mode: "daily" }   (GitHub Action jeden Morgen, auch ohne Konto)
//     Für jede gemerkte Marke + PLZ eine Abfrage, gemeinsam für alle Konten.
//     Läuft höchstens einmal in 20 Stunden; jeder weitere Aufruf tut nichts.
//     Darum braucht es keinen geheimen Schlüssel.
//
// Bereitstellen mit "Verify JWT" AUS: Der öffentliche Key der App ist kein JWT.
// Die Suche prüft das Konto selbst (auth.getUser).

import { createClient, type SupabaseClient } from 'npm:@supabase/supabase-js@2';

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};
const UA = { 'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)' };
const API = 'https://api.marktguru.de/api/v1/offers/search';
const SEARCHES_PER_HOUR = 30;
const DAILY_GAP_HOURS = 20;
const MAX_TARGETS = 200; // Sicherung: höchstens so viele Abfragen pro Tag
const HISTORY_DAYS = 730; // Preisverlauf: 2 Jahre

type Offer = {
  id: number;
  brand?: { name?: string };
  product?: { name?: string };
  advertisers?: { uniqueName?: string; name?: string }[];
  price?: number | null;
  oldPrice?: number | null;
  referencePrice?: number | null;
  unit?: { shortName?: string };
  description?: string | null;
  validityDates?: { from?: string; to?: string }[];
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

// ── marktguru ────────────────────────────────────────────────────────────────

let keys: { apiKey: string; clientKey: string; at: number } | null = null;

async function getKeys() {
  if (keys && Date.now() - keys.at < 6 * 3600_000) return keys;
  const html = await (await fetch('https://www.marktguru.de/', { headers: UA })).text();
  const found = [...html.matchAll(/<script\stype="application\/json">(.*?)<\/script>/gms)];
  if (!found.length) throw new Error('marktguru: keine Konfiguration gefunden');
  const cfg = JSON.parse(found[found.length - 1][1]).config ?? {};
  if (!cfg.apiKey || !cfg.clientKey) throw new Error('marktguru: Schlüssel fehlen');
  keys = { apiKey: cfg.apiKey, clientKey: cfg.clientKey, at: Date.now() };
  return keys;
}

async function searchOffers(q: string, zip: string): Promise<Offer[]> {
  const k = await getKeys();
  const url = new URL(API);
  for (const [name, v] of Object.entries({ as: 'web', q, limit: '100', offset: '0', zipCode: zip })) {
    url.searchParams.set(name, v);
  }
  const r = await fetch(url, { headers: { ...UA, 'x-apikey': k.apiKey, 'x-clientkey': k.clientKey } });
  if (r.status === 401 || r.status === 403) keys = null; // Schlüssel neu holen beim nächsten Mal
  if (!r.ok) throw new Error(`marktguru: HTTP ${r.status}`);
  const d = await r.json();
  return Array.isArray(d.results) ? d.results : [];
}

const cents = (v: number | null | undefined) => (typeof v === 'number' ? Math.round(v * 100) : null);
const day = (s: string | undefined) => (s && /^\d{4}-\d{2}-\d{2}/.test(s) ? s.slice(0, 10) : null);
const brandOf = (o: Offer) => (o.brand?.name ?? '').trim();
const productOf = (o: Offer) => (o.product?.name ?? '').trim();

/** Ein Angebot kann für mehrere Ketten gelten: je Kette eine Zeile. */
function toHits(offers: Offer[], zip: string) {
  const rows = [];
  for (const o of offers) {
    const brand = brandOf(o);
    const product = productOf(o);
    if (!o.id || !brand || !product) continue;
    const dates = o.validityDates ?? [];
    const from = dates.map((x) => day(x.from)).filter(Boolean).sort()[0] ?? null;
    const to = dates.map((x) => day(x.to)).filter(Boolean).sort().at(-1) ?? null;
    const chain = (o.advertisers ?? [])[0];
    rows.push({
      offer_id: o.id,
      zip,
      brand: brand.slice(0, 80),
      product: product.slice(0, 120),
      chain: chain?.uniqueName ?? 'unbekannt',
      chain_name: chain?.name ?? null,
      price_cents: cents(o.price),
      old_price_cents: cents(o.oldPrice),
      reference_price_cents: cents(o.referencePrice),
      unit: o.unit?.shortName ?? null,
      description: (o.description ?? '').replace(/\s+/g, ' ').trim().slice(0, 500) || null,
      valid_from: from,
      valid_to: to,
    });
  }
  return rows;
}

async function store(db: SupabaseClient, rows: ReturnType<typeof toHits>) {
  if (!rows.length) return;
  const { error } = await db.from('offer_hits').upsert(rows, { onConflict: 'offer_id,zip', ignoreDuplicates: false });
  if (error) throw new Error(`Speichern: ${error.message}`);
  // Preisverlauf: jedes Angebot einmal festhalten, nie überschreiben
  const history = rows.map(({ description: _d, ...r }) => r);
  const { error: hErr } = await db.from('offer_price_history')
    .upsert(history, { onConflict: 'offer_id,zip', ignoreDuplicates: true });
  if (hErr) throw new Error(`Verlauf: ${hErr.message}`);
}

// ── Arten ────────────────────────────────────────────────────────────────────

async function search(db: SupabaseClient, req: Request, q: string, zip: string) {
  const token = (req.headers.get('Authorization') ?? '').replace(/^Bearer\s+/i, '');
  const { data: auth } = await db.auth.getUser(token);
  const user = auth?.user;
  if (!user) return json({ error: 'not authenticated' }, 401);
  if (!/^\d{5}$/.test(zip)) return json({ error: 'bad zip' }, 400);
  const term = q.trim().slice(0, 60);
  if (term.length < 2) return json({ error: 'bad query' }, 400);

  const since = new Date(Date.now() - 3600_000).toISOString();
  const { count } = await db.from('offer_melder_runs').select('id', { count: 'exact', head: true })
    .eq('kind', 'search').eq('user_id', user.id).gte('at', since);
  if ((count ?? 0) >= SEARCHES_PER_HOUR) return json({ error: 'too many searches' }, 429);

  const offers = await searchOffers(term, zip);
  const rows = toHits(offers, zip);
  await store(db, rows);
  await db.from('offer_melder_runs').insert({ kind: 'search', user_id: user.id, requests: 1, hits: rows.length });

  // Gruppen: Marke + Produkt, mit den aktuellen Angeboten (günstigstes zuerst)
  const groups = new Map<string, { brand: string; product: string; offers: typeof rows }>();
  for (const r of rows) {
    const key = `${r.brand}\u0000${r.product}`;
    if (!groups.has(key)) groups.set(key, { brand: r.brand, product: r.product, offers: [] });
    groups.get(key)!.offers.push(r);
  }
  const result = [...groups.values()]
    .map((g) => ({ ...g, offers: g.offers.sort((a, b) => (a.price_cents ?? 1e9) - (b.price_cents ?? 1e9)) }))
    .sort((a, b) => b.offers.length - a.offers.length)
    .slice(0, 30);
  return json({ groups: result });
}

async function daily(db: SupabaseClient) {
  const since = new Date(Date.now() - DAILY_GAP_HOURS * 3600_000).toISOString();
  const { count } = await db.from('offer_melder_runs').select('id', { count: 'exact', head: true })
    .eq('kind', 'daily').gte('at', since);
  if ((count ?? 0) > 0) return json({ skipped: 'ran recently' });
  // Sofort eintragen: parallele Aufrufe laufen nicht doppelt
  const { data: run } = await db.from('offer_melder_runs').insert({ kind: 'daily' }).select('id').single();

  const { data: watches, error } = await db.from('offer_watches').select('brand, product, zip');
  if (error) throw new Error(error.message);
  // Eine Abfrage je Marke + PLZ, danach auf die gemerkten Produkte filtern
  const targets = new Map<string, { brand: string; zip: string; products: Set<string> }>();
  for (const w of watches ?? []) {
    const key = `${w.brand}\u0000${w.zip}`;
    if (!targets.has(key)) targets.set(key, { brand: w.brand, zip: w.zip, products: new Set() });
    targets.get(key)!.products.add(w.product);
  }
  let requests = 0;
  let hits = 0;
  const problems: string[] = [];
  for (const t of [...targets.values()].slice(0, MAX_TARGETS)) {
    try {
      const offers = await searchOffers(t.brand, t.zip);
      requests++;
      const any = t.products.has('*'); // alles von dieser Marke
      const rows = toHits(offers, t.zip).filter((r) =>
        (r.brand === t.brand && t.products.has(r.product)) ||
        (any && r.brand.toLowerCase().includes(t.brand.toLowerCase())));
      await store(db, rows);
      hits += rows.length;
    } catch (e) {
      problems.push(`${t.brand}/${t.zip}: ${(e as Error).message}`);
    }
    await new Promise((ok) => setTimeout(ok, 1500)); // freundlich bleiben
  }
  // Alte Treffer aufräumen (eine Woche nach Ablauf)
  const old = new Date(Date.now() - 7 * 86400_000).toISOString().slice(0, 10);
  await db.from('offer_hits').delete().lt('valid_to', old);
  // Preisverlauf 2 Jahre aufbewahren (Freigabe Magnus 12.12.)
  const twoYears = new Date(Date.now() - HISTORY_DAYS * 86400_000).toISOString().slice(0, 10);
  await db.from('offer_price_history').delete().lt('valid_to', twoYears);
  await db.from('offer_price_history').delete().is('valid_to', null).lt('first_seen', twoYears);
  await db.from('offer_melder_runs').update({ requests, hits, note: problems.join('; ').slice(0, 300) || null })
    .eq('id', run?.id ?? -1);
  return json({ targets: targets.size, requests, hits, problems });
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS });
  if (req.method !== 'POST') return json({ error: 'POST only' }, 405);
  const db = createClient(Deno.env.get('SUPABASE_URL')!, serverKey(), { auth: { persistSession: false } });
  try {
    const body = await req.json().catch(() => ({}));
    if (body.mode === 'search') return await search(db, req, String(body.q ?? ''), String(body.zip ?? ''));
    if (body.mode === 'daily') return await daily(db);
    return json({ error: 'unknown mode' }, 400);
  } catch (e) {
    console.error(e);
    return json({ error: (e as Error).message }, 502);
  }
});
