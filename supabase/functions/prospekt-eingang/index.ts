// supabase/functions/prospekt-eingang/index.ts
//
// Nimmt die ausgelesenen Prospekt-Angebote der Pipeline (Repo prospekt_pipeline,
// läuft wöchentlich auf dem PC) an. Aufrufer ist nur uploader.py, nie die App.
//
//   POST, Kopfzeile x-prospekt-secret: <PROSPEKT_EINGANG_SECRET>
//   { retailer: "lidl", offers: [{ name, brand?, quantity?, price_cents?,
//     original_price_cents?, app_price_cents?, unit_price_text?, note?,
//     category?, valid_from?, valid_until }] }
//
// Immer der ganze noch gültige Stand einer Kette. replace_leaflet_offers ersetzt
// ihn in einer Transaktion und lehnt einen Mengeneinbruch ab (409).
//
// Ohne Secret PROSPEKT_EINGANG_SECRET antwortet die Funktion mit 503 (nichts offen).
// Bereitstellen mit "Verify JWT" AUS (Schutz über das Secret).

import { createClient } from 'npm:@supabase/supabase-js@2';

// Muss zu RETAILERS in config.py der Pipeline passen. Ketten, die auch PrijsProfeet
// liefert, zeigt die App nur von dort (ChainOfferApi.loadAll).
export const RETAILERS = ['lidl', 'kaufland', 'rewe', 'edeka', 'aldi_nord', 'aldi_sued', 'netto', 'penny', 'norma', 'dm', 'rossmann'];
const MAX_OFFERS = 5000;
const MAX_BODY = 5_000_000;
const MAX_BAD_SHARE = 0.1;

/** Server-Schlüssel: neue Projekte haben SUPABASE_SECRET_KEYS (JSON), ältere den service_role-Key. */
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
  return new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });
}

/** Vergleich ohne Zeitunterschied je nach Übereinstimmung. */
export function sameSecret(a: string, b: string): boolean {
  if (!a || !b || a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

const text = (v: unknown, max: number) => (typeof v === 'string' && v.trim() ? v.trim().slice(0, max) : null);
const cents = (v: unknown) => (typeof v === 'number' && Number.isInteger(v) && v > 0 && v <= 1_000_000 ? v : null);
const day = (v: unknown) => {
  if (typeof v !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(v)) return null;
  const d = new Date(`${v}T00:00:00Z`);
  return !Number.isNaN(d.getTime()) && d.toISOString().slice(0, 10) === v ? v : null;
};

/** Geprüfte Zeile oder null (ohne Namen, Enddatum oder Preis). */
export function toRow(o: unknown) {
  if (!o || typeof o !== 'object') return null;
  const r = o as Record<string, unknown>;
  const name = text(r.name, 300);
  const until = day(r.valid_until);
  const from = day(r.valid_from);
  const price = cents(r.price_cents);
  const app = cents(r.app_price_cents);
  if (!name || !until || (from && from > until) || (price === null && app === null)) return null;
  return {
    name,
    brand: text(r.brand, 120),
    quantity: text(r.quantity, 60),
    price_cents: price,
    original_price_cents: cents(r.original_price_cents),
    app_price_cents: app,
    unit_price_text: text(r.unit_price_text, 80),
    note: text(r.note, 300),
    category: text(r.category, 60),
    valid_from: from,
    valid_until: until,
  };
}

export async function handle(req: Request) {
  if (req.method !== 'POST') return json({ error: 'POST only' }, 405);
  const secret = Deno.env.get('PROSPEKT_EINGANG_SECRET') ?? '';
  // Ohne Secret ist der Eingang zu (fail closed)
  if (secret.length < 24) return json({ error: 'not configured' }, 503);
  if (!sameSecret(req.headers.get('x-prospekt-secret') ?? '', secret)) return json({ error: 'forbidden' }, 403);
  try {
    const raw = await req.text();
    if (raw.length > MAX_BODY) return json({ error: 'too large' }, 413);
    let body: Record<string, unknown> | null = null;
    try {
      body = JSON.parse(raw);
    } catch (_) {
      // unten als 400 gemeldet
    }
    if (!body || !RETAILERS.includes(body.retailer as string) || !Array.isArray(body.offers)) {
      return json({ error: 'bad request' }, 400);
    }
    if (body.offers.length > MAX_OFFERS) return json({ error: 'too large' }, 413);
    const rows = body.offers.map(toRow).filter((r) => r !== null);
    const rejected = body.offers.length - rows.length;
    // Viele kaputte Zeilen heißt: Format geändert. Dann lieber den alten Stand behalten.
    if (rejected > body.offers.length * MAX_BAD_SHARE) return json({ error: 'too many invalid offers', rejected }, 422);

    const db = createClient(Deno.env.get('SUPABASE_URL')!, serverKey(), { auth: { persistSession: false } });
    const { data, error } = await db.rpc('replace_leaflet_offers', { p_retailer: body.retailer, p_offers: rows });
    if (error?.message?.includes('leaflet_offers_incomplete')) return json({ error: 'incomplete' }, 409);
    if (error) throw new Error('replace failed');
    return json({ stored: data, rejected });
  } catch (e) {
    console.error('prospekt-eingang', e instanceof Error ? e.message : 'error');
    return json({ error: 'internal error' }, 500);
  }
}

Deno.serve((req) => handle(req));
