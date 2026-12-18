// supabase/functions/bon-eingang/index.ts
//
// Nimmt weitergeleitete eBons entgegen und legt die PDFs im Bon-Postfach des
// passenden Kontos ab (public.receipt_inbox). Aufrufer ist nur unser eigener
// Mail-Abruf (z. B. ein Google-Apps-Script am Projekt-Postfach), nie die App.
//
//   POST, Kopfzeile x-bon-secret: <BON_EINGANG_SECRET>
//   { to: "projekt+<code>@…" | [...], subject?: "…",
//     attachments: [{ filename, content_type, base64 }] }
//
// Der Code (12 Hex-Zeichen) nach dem "+" bestimmt das Konto. Gespeichert werden
// nur PDFs (geprüft am Dateianfang %PDF-), höchstens 5 je Mail und etwa 2 MB je
// Datei, höchstens 50 offene je Konto. Älter als 30 Tage wird gelöscht.
//
// Ohne Secret BON_EINGANG_SECRET antwortet die Funktion mit 503 (nichts offen).
// Bereitstellen mit "Verify JWT" AUS (Schutz über das Secret).

import { createClient, type SupabaseClient } from 'npm:@supabase/supabase-js@2';

const MAX_FILES = 5;
const MAX_B64 = 2_800_000;
const MAX_PENDING = 50;
const KEEP_DAYS = 30;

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

/** Postfach-Code aus der Empfängeradresse ("projekt+0a1b2c3d4e5f@gmail.com"). */
export function inboxCode(to: unknown): string | null {
  const list = Array.isArray(to) ? to : [to];
  for (const t of list) {
    if (typeof t !== 'string') continue;
    const m = t.toLowerCase().match(/\+([a-f0-9]{12})@/);
    if (m) return m[1];
  }
  return null;
}

/** Nur echte PDFs in erlaubter Größe; liefert sauberes Base64 oder null. */
export function pdfBase64(a: unknown): { filename: string | null; base64: string } | null {
  if (!a || typeof a !== 'object') return null;
  const { filename, base64 } = a as Record<string, unknown>;
  if (typeof base64 !== 'string') return null;
  const clean = base64.replace(/\s+/g, '');
  if (clean.length < 8 || clean.length > MAX_B64 || !/^[A-Za-z0-9+/]+={0,2}$/.test(clean)) return null;
  // "%PDF-" als Base64 beginnt mit "JVBERi0"
  if (!clean.startsWith('JVBERi0')) return null;
  const name = typeof filename === 'string' && filename.trim() ? filename.trim().slice(0, 200) : null;
  return { filename: name, base64: clean };
}

async function store(db: SupabaseClient, body: Record<string, unknown>, now: Date) {
  // Aufräumen zuerst, damit volle Postfächer sich von selbst leeren
  const cutoff = new Date(now.getTime() - KEEP_DAYS * 86_400_000).toISOString();
  await db.from('receipt_inbox').delete().lt('received_at', cutoff);

  const code = inboxCode(body.to);
  if (!code) return json({ stored: 0, reason: 'no code' });
  const { data: owner, error } = await db.from('receipt_inbox_codes').select('user_id').eq('code', code).maybeSingle();
  if (error) throw new Error('lookup failed');
  // Unbekannter Code: still verwerfen (der Abruf soll die Mail nicht erneut schicken)
  if (!owner) return json({ stored: 0, reason: 'unknown code' });

  const files = (Array.isArray(body.attachments) ? body.attachments : []).map(pdfBase64).filter(Boolean).slice(0, MAX_FILES) as {
    filename: string | null;
    base64: string;
  }[];
  if (!files.length) return json({ stored: 0, reason: 'no pdf' });

  const { count } = await db.from('receipt_inbox').select('id', { count: 'exact', head: true }).eq('user_id', owner.user_id);
  const room = Math.max(0, MAX_PENDING - (count ?? 0));
  if (!room) return json({ stored: 0, reason: 'inbox full' });

  const subject = typeof body.subject === 'string' && body.subject.trim() ? body.subject.trim().slice(0, 200) : null;
  const rows = files.slice(0, room).map((f) => ({
    user_id: owner.user_id,
    subject,
    filename: f.filename,
    pdf_base64: f.base64,
    received_at: now.toISOString(),
  }));
  const { error: insErr } = await db.from('receipt_inbox').insert(rows);
  if (insErr) throw new Error('insert failed');
  return json({ stored: rows.length });
}

export async function handle(req: Request, opts: { now?: Date } = {}) {
  if (req.method !== 'POST') return json({ error: 'POST only' }, 405);
  const secret = Deno.env.get('BON_EINGANG_SECRET') ?? '';
  // Ohne Secret ist der Eingang zu (fail closed)
  if (secret.length < 24) return json({ error: 'not configured' }, 503);
  if (!sameSecret(req.headers.get('x-bon-secret') ?? '', secret)) return json({ error: 'forbidden' }, 403);
  try {
    const parsed = await req.json().catch(() => null);
    if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) return json({ error: 'bad request' }, 400);
    const db = createClient(Deno.env.get('SUPABASE_URL')!, serverKey(), { auth: { persistSession: false } });
    return await store(db, parsed as Record<string, unknown>, opts.now ?? new Date());
  } catch (e) {
    console.error('bon-eingang', e instanceof Error ? e.message : 'error');
    return json({ error: 'internal error' }, 500);
  }
}

Deno.serve((req) => handle(req));
