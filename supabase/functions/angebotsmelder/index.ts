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
//     Nach einem erfolgreichen Lauf 20 Stunden Ruhe. Nach einem Fehler oder
//     wenn die Zeit nicht reichte, neuer Versuch frühestens nach 30 Minuten,
//     höchstens 3 Fehlversuche in 20 h. Eine Wiederholung holt nur, was fehlt;
//     zusammen bleibt es bei höchstens MAX_TARGETS Abfragen in 20 h.
//     Darum braucht es keinen geheimen Schlüssel. Braucht die Spalte
//     offer_melder_runs.done (Migration 20261227000002).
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
const RUN_GAP_HOURS = 20; // nach einem erfolgreichen Lauf
const RETRY_MINUTES = 30; // nach einem Fehler oder unfertigen Lauf
const MAX_FAILS = 3; // Fehlversuche in 20 h
const MAX_RUNS = 6; // Läufe in 20 h, auch unfertige ohne Fehler
const MAX_TARGETS = 200; // Sicherung: höchstens so viele Abfragen pro Tag
const HISTORY_DAYS = 730; // Preisverlauf: 2 Jahre
const TIMEOUT_MS = 10_000;
const BUDGET_MS = 70_000; // danach keine neue Abfrage (Grenze der Plattform: 150 s)
const MAX_FAILS_IN_A_ROW = 3; // dann ist marktguru gestört: aufhören statt weiter anklopfen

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
  const html = await (await fetch('https://www.marktguru.de/', { headers: UA, signal: AbortSignal.timeout(TIMEOUT_MS) })).text();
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
  const r = await fetch(url, {
    headers: { ...UA, 'x-apikey': k.apiKey, 'x-clientkey': k.clientKey },
    signal: AbortSignal.timeout(TIMEOUT_MS),
  });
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

type Run = { id: number; at: string; note: string | null; requests: number; done: string[] | null };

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
    const { data, error } = await db.from('offer_melder_runs').select('id, at, note, requests, done')
      .eq('kind', 'daily').gte('at', since);
    if (error) throw new Error('run log not readable');
    return (data ?? []) as Run[];
  };
  const earlier = await recent();
  const reason = skipReason(earlier, now);
  if (reason) return { skip: reason };
  const { data, error } = await db.from('offer_melder_runs').insert({ kind: 'daily', at: now.toISOString(), note: 'running' }).select('id').single();
  if (error || !data) throw new Error('run log not writable');
  const raced = skipReason((await recent()).filter((r) => r.id < data.id), now);
  if (!raced) return { id: data.id, earlier };
  await db.from('offer_melder_runs').delete().eq('id', data.id);
  return { skip: raced };
}

async function daily(db: SupabaseClient) {
  const run = await claimRun(db, new Date());
  if ('skip' in run) return json({ skipped: run.skip });
  const deadline = Date.now() + BUDGET_MS;

  const { data: watches, error } = await db.from('offer_watches').select('brand, product, zip');
  if (error) throw new Error(error.message);
  // Eine Abfrage je Marke + PLZ, danach auf die gemerkten Produkte filtern
  const targets = new Map<string, { brand: string; zip: string; products: Set<string> }>();
  for (const w of watches ?? []) {
    const key = `${w.brand}|${w.zip}`;
    if (!targets.has(key)) targets.set(key, { brand: w.brand, zip: w.zip, products: new Set() });
    targets.get(key)!.products.add(w.product);
  }
  let requests = 0;
  let hits = 0;
  let failsInARow = 0;
  const done: string[] = [];
  // Nach Art gezählt, ohne Marke und PLZ: Antwort und Protokoll sind öffentlich
  const failures = new Map<string, number>();
  const finished = new Set(run.earlier.flatMap((r) => r.done ?? []));
  const open = [...targets].slice(0, MAX_TARGETS).filter(([key]) => !finished.has(key));
  const quota = MAX_TARGETS - run.earlier.reduce((n, r) => n + r.requests, 0);
  for (const [key, t] of open.slice(0, Math.max(0, quota))) {
    if (Date.now() > deadline || failsInARow >= MAX_FAILS_IN_A_ROW) break;
    requests++;
    try {
      const offers = await searchOffers(t.brand, t.zip);
      const any = t.products.has('*'); // alles von dieser Marke
      const rows = toHits(offers, t.zip).filter((r) =>
        (r.brand === t.brand && t.products.has(r.product)) ||
        (any && r.brand.toLowerCase().includes(t.brand.toLowerCase())));
      await store(db, rows);
      hits += rows.length;
      done.push(key);
      failsInARow = 0;
    } catch (e) {
      const kind = e instanceof Error && /^(marktguru|Speichern|Verlauf): /.test(e.message) ? e.message : 'marktguru: nicht erreichbar';
      failures.set(kind, (failures.get(kind) ?? 0) + 1);
      failsInARow++;
    }
    // Zwischenstand, falls der Lauf abbricht: nichts doppelt abfragen
    if (requests % 10 === 0) await db.from('offer_melder_runs').update({ requests, done }).eq('id', run.id);
    await new Promise((ok) => setTimeout(ok, 1500)); // freundlich bleiben
  }
  // Alte Treffer aufräumen (eine Woche nach Ablauf)
  const old = new Date(Date.now() - 7 * 86400_000).toISOString().slice(0, 10);
  await db.from('offer_hits').delete().lt('valid_to', old);
  // Preisverlauf 2 Jahre aufbewahren (Freigabe Magnus 12.12.)
  const twoYears = new Date(Date.now() - HISTORY_DAYS * 86400_000).toISOString().slice(0, 10);
  await db.from('offer_price_history').delete().lt('valid_to', twoYears);
  await db.from('offer_price_history').delete().is('valid_to', null).lt('first_seen', twoYears);
  const problems = [...failures].map(([kind, n]) => `${kind} (${n}×)`);
  // Tagesmenge aufgebraucht = fertig für heute, sonst beim nächsten Anstoß weiter
  const remaining = quota > requests ? open.length - done.length : 0;
  const note = problems.join('; ').slice(0, 300) || (remaining ? `weiter: ${remaining} offen` : null);
  const { error: logError } = await db.from('offer_melder_runs').update({ requests, hits, note, done }).eq('id', run.id);
  if (logError) problems.push('Protokoll nicht geschrieben');
  return json({ targets: targets.size, requests, hits, remaining, problems });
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
