// Holt die Ersatzschriften der Flutter-Engine nach app/web/fonts/, damit die App
// sie vom eigenen Server lädt und nicht von fonts.gstatic.com (Datenschutz).
//
//   node app/tool/web_fonts/holen.js             (Liste der Flutter-Version aus dem Deploy-Workflow, nicht vom PC)
//   node app/tool/web_fonts/holen.js --pruefen   (CI: installierte Engine nur vergleichen)
//
// Nach einem Flutter-Update erneut ausführen: Die Engine verlangt genau die
// Dateinamen aus ihrer Schriftliste. backend_tests/test_eigene_dateien.js prüft
// in der CI, dass alle da sind. Schriften mit sehr vielen Zeichen (Chinesisch,
// Japanisch, Koreanisch) lassen wir weg: rund 560 Dateien.
'use strict';
const fs = require('fs');
const path = require('path');
const { execSync } = require('child_process');

const OUT = path.join(__dirname, '../../web/fonts');
const ROBOTO_IN = ['canvaskit/fonts.dart', 'skwasm/skwasm_impl/font_collection.dart'];
const LISTE = path.join(__dirname, 'liste.json');
const WANTED = [/^Noto Color Emoji/, /^Noto Sans Symbols/, /^Noto Sans \d+$/, /^Noto Sans$/, /^Noto Sans Math$/, /^Noto Music$/,
  /^Noto Sans (Arabic|Hebrew|Thai|Devanagari|Armenian|Georgian|Bengali|Tamil)$/];

/** Alle [Name, Pfad] aus der Schriftliste der Engine. */
function parseFonts(source) {
  return [...source.matchAll(/'(Noto [^']+)',\s*'([^']+\.(?:woff2|ttf|otf))'/g)].map((m) => [m[1], m[2]]);
}

/** Schriftliste der Version, mit der die CI baut. Der PC kann eine andere haben. */
async function fromWorkflow() {
  const yml = fs.readFileSync(path.join(__dirname, '../../../.github/workflows/deploy_gh_pages.yml'), 'utf8');
  const versions = [...new Set([...yml.matchAll(/flutter-version: '([\d.]+)'/g)].map((m) => m[1]))];
  if (versions.length !== 1) throw new Error('Flutter-Version im Workflow nicht eindeutig: ' + versions);
  const base = `https://raw.githubusercontent.com/flutter/flutter/${versions[0]}/engine/src/flutter/lib/web_ui/lib/src/engine/`;
  const get = async (f) => { const r = await fetch(base + f); if (!r.ok) throw new Error(f + ': ' + r.status); return r.text(); };
  console.log('Flutter ' + versions[0]);
  return { data: await get('font_fallback_data.dart'), roboto: (await Promise.all(ROBOTO_IN.map(get))).join('\n') };
}

/** Schriftliste der installierten Engine. */
function fromInstalled() {
  const root = process.argv.slice(2).find((a) => !a.startsWith('--')) || path.resolve(execSync(process.platform === 'win32' ? 'where flutter' : 'which flutter').toString().split(/\r?\n/)[0], '../..');
  const engine = path.join(root, 'bin/cache/flutter_web_sdk/lib/_engine/engine');
  // Grundschrift (Roboto) überall suchen, damit ein Umzug in der Engine auffällt
  const read = (dir) => fs.readdirSync(dir, { withFileTypes: true }).flatMap((e) => e.isDirectory() ? read(path.join(dir, e.name))
    : e.name.endsWith('.dart') ? [fs.readFileSync(path.join(dir, e.name), 'utf8')] : []);
  return { data: fs.readFileSync(path.join(engine, 'font_fallback_data.dart'), 'utf8'), roboto: read(engine).join('\n') };
}

async function main() {
  const { data, roboto } = process.argv.includes('--pruefen') ? fromInstalled() : await fromWorkflow();
  const fonts = parseFonts(data).filter(([n]) => WANTED.some((r) => r.test(n)));
  const files = [...new Set([...[...roboto.matchAll(/(roboto\/v\d+\/[\w-]+\.(?:woff2|ttf))/g)].map((m) => m[1]), ...fonts.map(([, p]) => p)])];
  if (process.argv.includes('--pruefen')) {
    const missing = files.filter((f) => !fs.existsSync(path.join(OUT, f)));
    if (!files.some((f) => /emoji/.test(f)) || missing.length) throw new Error('Schriften neu holen, es fehlen: ' + missing.join(', '));
    return console.log(files.length + ' Schriften passen zur Engine');
  }
  if (!files.some((f) => /^roboto/.test(f)) || !files.some((f) => /emoji/.test(f))) throw new Error('Roboto oder Emojis nicht in der Liste, Skript anpassen');
  fs.rmSync(OUT, { recursive: true, force: true }); // alte Versionen nicht mitschleppen
  let sum = 0;
  await Promise.all(files.map(async (p) => {
    const r = await fetch('https://fonts.gstatic.com/s/' + p);
    if (!r.ok) throw new Error(p + ': ' + r.status);
    const b = Buffer.from(await r.arrayBuffer());
    sum += b.length;
    fs.mkdirSync(path.dirname(path.join(OUT, p)), { recursive: true });
    fs.writeFileSync(path.join(OUT, p), b);
  }));
  fs.writeFileSync(LISTE, JSON.stringify(files.sort(), null, 1) + '\n');
  console.log(files.length + ' Schriften, ' + (sum / 1e6).toFixed(1) + ' MB');
}
main().catch((e) => { console.error(e); process.exit(1); });
