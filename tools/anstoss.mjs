// tools/anstoss.mjs
//
// node tools/anstoss.mjs <funktion> <mode>   (Umgebung: URL, KEY)
// Stößt eine Supabase-Funktion an und scheitert, wenn sie ein Problem meldet,
// auch bei HTTP 200. "skipped" (schon erledigt oder Wartezeit) ist kein Fehler.

const [name, mode] = process.argv.slice(2);
const { URL: base, KEY: key } = process.env;

const fail = (message) => {
  // ::error:: macht die Zeile in der Übersicht des Laufs sichtbar
  console.log(`::error::${name}: ${message}`);
  process.exitCode = 1;
};

/** Meldung der Funktion → Problem als Text, oder null. */
function problemOf(status, body) {
  if (!body || typeof body !== 'object') return `HTTP ${status}, keine JSON-Antwort`;
  if (body.error) return `HTTP ${status}, ${body.error}`;
  if (status !== 200) return `HTTP ${status}`;
  if (body.skipped) return null;
  if (Array.isArray(body.problems) && body.problems.length) return body.problems.join('; ');
  return body.problem ? String(body.problem) : null;
}

if (!name || !mode || !base) {
  fail('Aufruf: URL=… KEY=… node tools/anstoss.mjs <funktion> <mode>');
} else {
  try {
    const res = await fetch(`${base}/functions/v1/${name}`, {
      method: 'POST',
      headers: { apikey: key ?? '', 'Content-Type': 'application/json' },
      body: JSON.stringify({ mode }),
      signal: AbortSignal.timeout(170_000), // Grenze der Plattform: 150 s
    });
    const raw = await res.text();
    console.log(raw.slice(0, 2000));
    let body = null;
    try {
      body = JSON.parse(raw);
    } catch {
      // problemOf meldet es
    }
    const problem = problemOf(res.status, body);
    if (problem) fail(problem);
  } catch (e) {
    fail(`nicht erreichbar (${e.name})`);
  }
}
