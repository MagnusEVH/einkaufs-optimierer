// Füllt Impressum und Datenschutz im fertigen Web-Build.
//
//   node app/tool/legal/fuellen.js --pruefen      schreibt "true" oder "false" (Angaben vollständig?)
//   node app/tool/legal/fuellen.js <build/web>    füllt die Seiten oder entfernt sie, wenn etwas fehlt
//
// Angaben kommen aus Umgebungsvariablen (GitHub-Secrets), nie aus dem Repo.
const fs = require('fs');
const path = require('path');

const PFLICHT = ['IMPRINT_NAME', 'IMPRINT_STREET', 'IMPRINT_CITY', 'IMPRINT_EMAIL'];
const SEITEN = ['impressum', 'datenschutz'];

const wert = (env, k) => (env[k] || '').trim();
const fehlend = (env) => PFLICHT.filter((k) => !wert(env, k));
const html = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');

function seite(text, env) {
  const block = (t, name, an) =>
    t.replace(new RegExp(`<!--${name}-->([\\s\\S]*?)<!--/${name}-->`, 'g'), (_, inhalt) => (an ? inhalt : ''));
  let t = block(text, 'PHONE', wert(env, 'IMPRINT_PHONE'));
  t = block(t, 'BON', wert(env, 'RECEIPT_INBOX_ADDRESS'));
  t = t.replace(/<!--(?!\[)[\s\S]*?-->\s*/g, ''); // Hinweise für Entwickler
  t = t.replace(/__(IMPRINT_[A-Z]+)__/g, (_, k) => html(wert(env, k)));
  if (/__IMPRINT_|<!--/.test(t)) throw new Error('Platzhalter übrig');
  return t;
}

function fuellen(web, env) {
  const fehlt = fehlend(env);
  for (const s of SEITEN) {
    const datei = path.join(web, s, 'index.html');
    if (fehlt.length) fs.rmSync(path.join(web, s), { recursive: true, force: true });
    else fs.writeFileSync(datei, seite(fs.readFileSync(datei, 'utf8'), env));
  }
  return fehlt;
}

module.exports = { fehlend, seite, fuellen, PFLICHT };

if (require.main === module) {
  const arg = process.argv[2];
  if (arg === '--pruefen') {
    console.log(String(fehlend(process.env).length === 0));
  } else {
    // Nur Namen der Variablen ausgeben, nie die Werte
    const fehlt = fuellen(arg, process.env);
    console.log(fehlt.length
      ? `::warning::Impressum und Datenschutz nicht veröffentlicht, es fehlt: ${fehlt.join(', ')}`
      : 'Impressum und Datenschutz gefüllt');
  }
}
