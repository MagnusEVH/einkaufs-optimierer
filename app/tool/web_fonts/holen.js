// Holt die Ersatzschriften der Flutter-Engine nach app/web/fonts/, damit die App
// sie vom eigenen Server lädt und nicht von fonts.gstatic.com (Datenschutz).
//
//   node app/tool/web_fonts/holen.js [<flutter-ordner>]
//   node app/tool/web_fonts/holen.js --pruefen   (CI: nur vergleichen)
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
const LISTE = path.join(__dirname, 'liste.json');
const WANTED = [/^Noto Color Emoji/, /^Noto Sans Symbols/, /^Noto Sans \d+$/, /^Noto Sans$/, /^Noto Sans Math$/, /^Noto Music$/,
  /^Noto Sans (Arabic|Hebrew|Thai|Devanagari|Armenian|Georgian|Bengali|Tamil)$/];

/** Alle [Name, Pfad] aus der Schriftliste der Engine. */
function parseFonts(source) {
  return [...source.matchAll(/'(Noto [^']+)',\s*'([^']+\.(?:woff2|ttf|otf))'/g)].map((m) => [m[1], m[2]]);
}

async function main() {
  const root = process.argv.slice(2).find((a) => !a.startsWith('--')) || path.resolve(execSync(process.platform === 'win32' ? 'where flutter' : 'which flutter').toString().split(/\r?\n/)[0], '../..');
  const engine = path.join(root, 'bin/cache/flutter_web_sdk/lib/_engine/engine');
  const fonts = parseFonts(fs.readFileSync(path.join(engine, 'font_fallback_data.dart'), 'utf8')).filter(([n]) => WANTED.some((r) => r.test(n)));
  // Grundschrift der Engine (Roboto), steht in canvaskit/fonts.dart bzw. skwasm
  const grep = (dir) => fs.readdirSync(dir, { withFileTypes: true }).flatMap((e) => e.isDirectory() ? grep(path.join(dir, e.name))
    : e.name.endsWith('.dart') ? [...fs.readFileSync(path.join(dir, e.name), 'utf8').matchAll(/(roboto\/v\d+\/[\w-]+\.(?:woff2|ttf))/g)].map((m) => m[1]) : []);
  const files = [...new Set([...grep(engine), ...fonts.map(([, p]) => p)])];
  if (process.argv.includes('--pruefen')) {
    const missing = files.filter((f) => !fs.existsSync(path.join(OUT, f)));
    if (!files.some((f) => /emoji/.test(f)) || missing.length) throw new Error('Schriften neu holen, es fehlen: ' + missing.join(', '));
    return console.log(files.length + ' Schriften passen zur Engine');
  }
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
