// Baut Logo, Schriftzug und alle Icons der Marke Korbster: node app/tool/branding/bauen.js
// Einzige Vorlage für das Logo. Nur auf ausdrücklichen Auftrag ändern.
const fs = require('fs'), path = require('path'), os = require('os'), { execFileSync } = require('child_process');
const CHROME = process.env.CHROME || 'C:/Program Files (x86)/Google/Chrome/Application/chrome.exe';
const APP = path.join(__dirname, '../..'), TMP = fs.mkdtempSync(path.join(os.tmpdir(), 'korbster-'));
const MARINE = { g: '#14233F', f: '#F5EFE2', a: '#C39A5B' }, HELL = { g: '#F1E9D8', f: '#14233F', a: '#7B2233' };

// Alle Formen als Liste, daraus entstehen SVG, PNG und das Startbild.
// f = Farbe: g Gesicht/Grund, f Form, a Akzent. b = Strichbreite, ohne b gefüllt. t = Teil für die Startanimation
const KORB = [
  { t: 'henkel', d: 'M52 98L52 92C52 65.5 73.5 44 100 44C126.5 44 148 65.5 148 92L148 98', f: 'a', b: 12 },
  { d: 'M34.5 94L165.5 94C169.8 94 172.6 97.2 172 101.4C166.8 140.6 138 168 100 168C62 168 33.2 140.6 28 101.4C27.4 97.200 30.2 94 34.5 94Z', f: 'f' },
  { t: 'auge', k: [78, 119, 8], f: 'g' },
  { t: 'offen', k: [122, 119, 8], f: 'g', nurStart: true },
  { t: 'zu', d: 'M112 121Q122 111 132 121', f: 'g', b: 7 },
  { d: 'M80 136Q102 152 122 133', f: 'g', b: 7 },
];
// Schriftzug: eigene runde Buchstaben aus einer gleich breiten Linie, passend zum Henkel. w = Buchstabe
const WORT = [
  { w: 0, d: 'M-4 0L-4 60M31 0C22 14 12 26 -1 34M9 27C19 33 28 46 33 60', f: 'f', b: 13 },
  { w: 1, k: [71, 40, 20], f: 'f', b: 13 },
  { w: 2, d: 'M107 20L107 60M107 39C108 26 117 18 128 21', f: 'f', b: 13 },
  { w: 3, d: 'M147 0L147 60', f: 'f', b: 13 }, { w: 3, k: [167, 40, 20], f: 'f', b: 13 },
  { w: 4, d: 'M236 27C231 21 225 20 221 20C214 20 209 24 209 30C209 42 237 37 237 50C237 56 231 60 223 60C216 60 211 58 207 53', f: 'f', b: 13 },
  { w: 5, d: 'M264 3L264 48C264 56 269 60 277 59', f: 'f', b: 13 }, { w: 5, d: 'M252 21L277 21', f: 'a', b: 13 },
  { w: 6, d: 'M298 40L334 40C334 28 326 20 315 20C304 20 295 29 295 40C295 51 304 60 315 60C323 60 329 57 333 52', f: 'f', b: 13 },
  { w: 7, d: 'M355 20L355 60M355 39C356 26 365 18 376 21', f: 'f', b: 13 },
];
const teil = (e, farben, klasse = '') => {
  const art = e.b ? `fill="none" stroke="${farben[e.f]}" stroke-width="${e.b}" stroke-linecap="round" stroke-linejoin="round"` : `fill="${farben[e.f]}"`;
  return (e.k ? `<circle cx="${e.k[0]}" cy="${e.k[1]}" r="${e.k[2]}" ` : `<path d="${e.d}" `) + art + klasse + '/>';
};
const korb = (farben, g) => KORB.filter((e) => !e.nurStart).map((e) => teil(e, { ...farben, g })).join('\n  ');
const svg = (box, inhalt) => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="${box}">\n  ${inhalt}\n</svg>\n`;
const LOGO = svg('26 38 148 132', korb(HELL, HELL.g));
const WORTBOX = '-11 -9 398 76'; // Breite 398 auch in core/widgets/korbster_logo.dart
const SCHRIFT = svg(WORTBOX, WORT.map((e) => teil(e, HELL)).join('\n  '));
// z = Größe des Korbs auf der Kachel, r = Eckenradius
const kachel = (r, z) => svg('0 0 200 200', `<rect width="200" height="200" rx="${r}" fill="${MARINE.g}"/>
  <g transform="translate(100 100) scale(${z}) translate(-100 -107)">${korb(MARINE, MARINE.g)}</g>`);

const png = (bild, ziel, b, h) => {
  const s = path.join(TMP, 'b.html');
  fs.writeFileSync(s, `<!doctype html><style>*{margin:0}svg{display:block;width:${b}px;height:${h}px}</style>${bild}`);
  fs.mkdirSync(path.dirname(path.join(APP, ziel)), { recursive: true });
  // Kleine Fenster kann Chrome nicht, deshalb groß aufnehmen lassen, wenn nötig
  execFileSync(CHROME, ['--headless=new', '--hide-scrollbars', '--force-device-scale-factor=1', '--default-background-color=00000000',
    `--user-data-dir=${path.join(TMP, 'p')}`, `--window-size=${b},${h}`, `--screenshot=${path.join(APP, ziel)}`, 'file:///' + s.replace(/\\/g, '/')], { stdio: 'ignore' });
};
const schreib = (ziel, t) => fs.writeFileSync(path.join(APP, ziel), t);

schreib('assets/branding/korbster.svg', LOGO);
schreib('assets/branding/korbster_schrift.svg', SCHRIFT);
schreib('web/icons/korbster.svg', LOGO);
schreib('web/icons/korbster_schrift.svg', SCHRIFT);
schreib('web/favicon.svg', kachel(46, 1.12));
// Startbild: dieselben Formen direkt in index.html, mit Klassen für die Bewegung
const START = `<svg class="crest" viewBox="26 38 148 132" aria-hidden="true">${KORB.map((e) => teil(e, HELL, e.t ? ` class="k-${e.t}"` : '')).join('')}</svg>
      <div class="loading-text"><svg class="wort" viewBox="${WORTBOX}" role="img" aria-label="Korbster">${WORT.map((e) => teil(e, HELL, ` class="w${e.w}"`)).join('')}</svg>`;
const seite = path.join(APP, 'web/index.html'), html = fs.readFileSync(seite, 'utf8');
const neu = html.replace(/(<!-- korbster: erzeugt von bauen\.js -->)[\s\S]*?(<!-- korbster ende -->)/, (_, a, b) => `${a}\n      ${START}${b}`);
if (!neu.includes(START)) throw new Error('Platz für das Logo in index.html fehlt');
fs.writeFileSync(seite, neu);
// Für die App: eine große Vorlage, die weich verkleinert wird. Als Pfad gezeichnet hätten Kurven in Flutter Web Treppen
png(LOGO, 'assets/branding/korbster.png', 1184, 1056);
// Derselbe Korb für marineblauen Grund (Kopf der Einkaufsliste)
png(svg('26 38 148 132', korb(MARINE, MARINE.g)), 'assets/branding/korbster_marine.png', 1184, 1056);
png(SCHRIFT, 'assets/branding/korbster_schrift.png', 1990, 380);
png(kachel(46, 1.12), 'web/favicon.png', 32, 32);
png(kachel(46, 1), 'web/icons/Icon-192.png', 192, 192);
png(kachel(46, 1), 'web/icons/Icon-512.png', 512, 512);
png(kachel(0, 0.82), 'web/icons/Icon-maskable-192.png', 192, 192);
png(kachel(0, 0.82), 'web/icons/Icon-maskable-512.png', 512, 512);
png(kachel(0, 1), 'web/icons/apple-touch-icon.png', 180, 180);
fs.rmSync(TMP, { recursive: true, force: true });
