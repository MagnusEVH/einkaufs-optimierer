// supabase/functions/wegplaner/index.ts
//
// Wegplaner für die Arbeitsroute: reicht Anfragen an OpenRouteService (ORS)
// weiter, damit der ORS-Schlüssel nie in der App steht.
//
//   { mode: "geocode", text: "Hauptstraße 1, Bingen" }
//     → { results: [{ label, lat, lon }] }   (höchstens 5, nur Deutschland)
//
//   { mode: "matrix", points: [[lat, lon], ...], profile?: "car" | "bike" | "walk" }
//     → { distances: [[m]], durations: [[s]] }   (2 bis 50 Punkte)
//
// Nur mit Konto (auth.getUser), wie die Suche im Angebotsmelder.
// Bereitstellen mit "Verify JWT" AUS: Der öffentliche Key der App ist kein JWT.
// Geheimnis: ORS_API_KEY (Edge Functions → Secrets). Kostenloser ORS-Plan,
// Tageslimits gelten für alle Konten zusammen.

import { createClient } from 'npm:@supabase/supabase-js@2';

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};
const ORS = 'https://api.openrouteservice.org';
const TIMEOUT_MS = 10_000; // ORS hängt sonst die Funktion auf
const MAX_POINTS = 50; // 50 × 50 = 2.500 Strecken, ORS erlaubt 3.500 pro Anfrage
const PROFILES: Record<string, string> = { car: 'driving-car', bike: 'cycling-regular', walk: 'foot-walking' };

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: { ...CORS, 'Content-Type': 'application/json' } });
}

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

function validPoint(p: unknown): p is [number, number] {
  return Array.isArray(p) && p.length === 2 &&
    typeof p[0] === 'number' && typeof p[1] === 'number' &&
    Math.abs(p[0]) <= 90 && Math.abs(p[1]) <= 180;
}

async function geocode(key: string, text: string) {
  const q = text.trim().slice(0, 200);
  if (q.length < 3) return json({ error: 'text too short' }, 400);
  const url = `${ORS}/geocode/search?text=${encodeURIComponent(q)}&boundary.country=DE&size=5`;
  const res = await fetch(url, { headers: { Authorization: key, Accept: 'application/json' }, signal: AbortSignal.timeout(TIMEOUT_MS) });
  if (!res.ok) return json({ error: `ors ${res.status}` }, 502);
  const data = await res.json();
  const results = (data.features ?? []).map((f: { properties?: { label?: string }; geometry?: { coordinates?: number[] } }) => ({
    label: f.properties?.label ?? '',
    lat: f.geometry?.coordinates?.[1],
    lon: f.geometry?.coordinates?.[0],
  })).filter((r: { lat?: number; lon?: number }) => typeof r.lat === 'number' && typeof r.lon === 'number');
  return json({ results });
}

async function matrix(key: string, points: unknown, profileName: unknown) {
  if (!Array.isArray(points) || points.length < 2 || points.length > MAX_POINTS || !points.every(validPoint)) {
    return json({ error: `points: 2 to ${MAX_POINTS} [lat, lon] pairs` }, 400);
  }
  const profile = PROFILES[typeof profileName === 'string' ? profileName : 'car'] ?? PROFILES.car;
  const res = await fetch(`${ORS}/v2/matrix/${profile}`, {
    method: 'POST',
    headers: { Authorization: key, 'Content-Type': 'application/json', Accept: 'application/json' },
    signal: AbortSignal.timeout(TIMEOUT_MS),
    body: JSON.stringify({
      locations: points.map(([lat, lon]) => [lon, lat]),
      metrics: ['distance', 'duration'],
      units: 'm',
    }),
  });
  if (!res.ok) return json({ error: `ors ${res.status}` }, 502);
  const data = await res.json();
  return json({ distances: data.distances, durations: data.durations, profile });
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS });
  if (req.method !== 'POST') return json({ error: 'POST only' }, 405);

  try {
    // Erst das Konto, dann alles andere (verrät Unangemeldeten nichts über die Einrichtung)
    const db = createClient(Deno.env.get('SUPABASE_URL')!, serverKey(), { auth: { persistSession: false } });
    const token = (req.headers.get('Authorization') ?? '').replace(/^Bearer\s+/i, '');
    const { data: auth } = await db.auth.getUser(token);
    if (!auth?.user) return json({ error: 'not authenticated' }, 401);

    const orsKey = Deno.env.get('ORS_API_KEY');
    if (!orsKey) return json({ error: 'not configured' }, 500);

    const parsed = await req.json().catch(() => null);
    const body = parsed && typeof parsed === 'object' ? parsed : {};
    if (body.mode === 'geocode') return await geocode(orsKey, String(body.text ?? ''));
    if (body.mode === 'matrix') return await matrix(orsKey, body.points, body.profile);
    return json({ error: 'unknown mode' }, 400);
  } catch (e) {
    console.error('wegplaner', e instanceof Error ? e.name : 'error');
    const timeout = e instanceof Error && e.name === 'TimeoutError';
    return json({ error: timeout ? 'ors timeout' : 'internal error' }, timeout ? 504 : 500);
  }
});
