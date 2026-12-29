// Baut die Artikelbilder aus bilder/*.js nach app/assets/item_icons/ (48, 96 und 144 px).
// Aufruf: node app/tool/icons/bauen.js
//
// bilder/*.js: { "<motiv-id>": '<SVG-Innenteil, viewBox 0 0 60 60>' }, in der App `bild:<motiv-id>`.
// Chrome zeichnet je Größe einen Bogen mit allen Bildern, hier wird er zerschnitten und
// jedes Bild als PNG mit höchstens 256 Farben gespeichert. Ohne zusätzliche Pakete.
const fs = require('fs'), path = require('path'), os = require('os'), zlib = require('zlib');
const { execFileSync } = require('child_process');
const CHROME = process.env.CHROME || 'C:/Program Files (x86)/Google/Chrome/Application/chrome.exe';
const ZIEL = path.join(__dirname, '../../assets/item_icons'), SPALTEN = 16;

const bilder = {};
for (const f of fs.readdirSync(path.join(__dirname, 'bilder')).filter(f => f.endsWith('.js')).sort()) {
  for (const [id, svg] of Object.entries(require(path.join(__dirname, 'bilder', f)))) {
    if (bilder[id]) throw new Error(`Motiv doppelt: ${id}`);
    if (!/^[a-z0-9-]+$/.test(id)) throw new Error(`Motiv-ID ungültig: ${id}`);
    bilder[id] = svg;
  }
}
const ids = Object.keys(bilder).sort();

// ── PNG lesen und schreiben ──
function liesPng(buf) {
  let p = 8, breite, hoehe, typ;
  const teile = [];
  while (p < buf.length) {
    const n = buf.readUInt32BE(p), art = buf.toString('latin1', p + 4, p + 8), d = buf.subarray(p + 8, p + 8 + n);
    if (art === 'IHDR') { breite = d.readUInt32BE(0); hoehe = d.readUInt32BE(4); typ = d[9]; if (d[8] !== 8 || typ !== 6 || d[12]) throw new Error('Bogen ist kein RGBA-PNG'); }
    if (art === 'IDAT') teile.push(d);
    p += 12 + n;
  }
  const roh = zlib.inflateSync(Buffer.concat(teile)), z = breite * 4, aus = Buffer.alloc(z * hoehe);
  for (let y = 0; y < hoehe; y++) {
    const filter = roh[y * (z + 1)];
    for (let x = 0; x < z; x++) {
      const a = x > 3 ? aus[y * z + x - 4] : 0, b = y ? aus[(y - 1) * z + x] : 0, c = x > 3 && y ? aus[(y - 1) * z + x - 4] : 0;
      const pa = Math.abs(b - c), pb = Math.abs(a - c), pc = Math.abs(a + b - 2 * c);
      const v = [0, a, b, (a + b) >> 1, pa <= pb && pa <= pc ? a : pb <= pc ? b : c][filter];
      aus[y * z + x] = roh[y * (z + 1) + 1 + x] + v;
    }
  }
  return { breite, hoehe, daten: aus };
}
function stueck(art, d) {
  const b = Buffer.alloc(12 + d.length);
  b.writeUInt32BE(d.length, 0); b.write(art, 4, 'latin1'); d.copy(b, 8);
  b.writeUInt32BE(zlib.crc32(b.subarray(4, 8 + d.length)), 8 + d.length);
  return b;
}

// Höchstens 256 Farben (Median Cut). Durchsichtigkeit zählt als vierter Kanal.
function palette(px) {
  const zahl = new Map();
  for (let i = 0; i < px.length; i += 4) { if (!px[i + 3]) px.fill(0, i, i + 4); const k = px.readUInt32BE(i); zahl.set(k, (zahl.get(k) || 0) + 1); }
  const kanal = (k, c) => (k >>> (24 - 8 * c)) & 255;
  const spanne = kiste => {
    let best = [0, 0];
    for (let c = 0; c < 4; c++) {
      let lo = 255, hi = 0;
      for (const [k] of kiste) { const v = kanal(k, c); if (v < lo) lo = v; if (v > hi) hi = v; }
      if (hi - lo > best[0]) best = [hi - lo, c];
    }
    return best;
  };
  const leer = zahl.has(0); zahl.delete(0);
  const kisten = [[...zahl]].filter(k => k.length).map(k => [k, spanne(k)]);
  while (kisten.length && kisten.length < (leer ? 255 : 256)) {
    kisten.sort((a, b) => b[1][0] * Math.sqrt(b[0].length) - a[1][0] * Math.sqrt(a[0].length));
    const [kiste, [weit, c]] = kisten[0];
    if (!weit) break;
    kiste.sort((a, b) => kanal(a[0], c) - kanal(b[0], c));
    const halb = kiste.reduce((s, e) => s + e[1], 0) / 2;
    let i = 0, s = 0;
    while (i < kiste.length - 1 && (s += kiste[i][1]) < halb) i++;
    i = Math.min(Math.max(i, 1), kiste.length - 1);
    const teile = [kiste.slice(0, i), kiste.slice(i)];
    kisten.splice(0, 1, ...teile.map(t => [t, spanne(t)]));
  }
  const farben = leer ? [[0, 0, 0, 0]] : [], platz = new Map([[0, 0]]);
  for (const [kiste] of kisten) {
    const n = kiste.reduce((s, e) => s + e[1], 0);
    for (const [k] of kiste) platz.set(k, farben.length);
    farben.push([0, 1, 2, 3].map(c => Math.round(kiste.reduce((s, [k, m]) => s + kanal(k, c) * m, 0) / n)));
  }
  // Durchsichtige Farben zuerst, dann bleibt die Tabelle tRNS kurz
  const ordnung = farben.map((_, i) => i).sort((a, b) => farben[a][3] - farben[b][3]), neu = [];
  ordnung.forEach((alt, i) => { neu[alt] = i; });
  return { farben: ordnung.map(i => farben[i]), index: k => neu[platz.get(k)] };
}
function schreibPng(px, g) {
  const { farben, index } = palette(px), bit = farben.length <= 16 ? 4 : 8, z = Math.ceil(g * bit / 8);
  const roh = Buffer.alloc((z + 1) * g);
  for (let y = 0; y < g; y++) for (let x = 0; x < g; x++) {
    const i = index(px.readUInt32BE((y * g + x) * 4)), o = y * (z + 1) + 1;
    if (bit === 8) roh[o + x] = i; else roh[o + (x >> 1)] |= x & 1 ? i : i << 4;
  }
  const kopf = Buffer.alloc(13); kopf.writeUInt32BE(g, 0); kopf.writeUInt32BE(g, 4); kopf[8] = bit; kopf[9] = 3;
  const klar = farben.filter(f => f[3] < 255).length;
  return Buffer.concat([Buffer.from('89504e470d0a1a0a', 'hex'), stueck('IHDR', kopf), stueck('PLTE', Buffer.from(farben.flatMap(f => f.slice(0, 3)))),
    ...(klar ? [stueck('tRNS', Buffer.from(farben.slice(0, klar).map(f => f[3])))] : []), stueck('IDAT', zlib.deflateSync(roh, { level: 9, memLevel: 9 })), stueck('IEND', Buffer.alloc(0))]);
}

// ── Bögen zeichnen und zerschneiden ──
const TMP = fs.mkdtempSync(path.join(process.env.ICON_TMP || os.tmpdir(), 'icons-'));
let summe = 0;
try {
  for (const [ordner, g] of [['', 48], ['2.0x', 96], ['3.0x', 144]]) {
    const b = SPALTEN * g, h = Math.ceil(ids.length / SPALTEN) * g, seite = path.join(TMP, 'b.html'), foto = path.join(TMP, `${g}.png`);
    fs.writeFileSync(seite, `<!doctype html><meta charset="utf-8"><style>*{margin:0}body{width:${b}px;display:flex;flex-wrap:wrap}svg{display:block;flex:none}</style>`
      + ids.map(id => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 60 60" width="${g}" height="${g}">${bilder[id]}</svg>`).join(''));
    // Fenster etwas höher: Chrome zieht im Kopflos-Modus die Titelleiste ab
    execFileSync(CHROME, ['--headless=new', '--hide-scrollbars', '--force-device-scale-factor=1', '--default-background-color=00000000', `--user-data-dir=${path.join(TMP, 'p')}`,
      `--window-size=${b},${h + 200}`, `--screenshot=${foto}`, 'file:///' + seite.replace(/\\/g, '/')], { stdio: 'ignore' });
    const bogen = liesPng(fs.readFileSync(foto));
    if (bogen.breite !== b || bogen.hoehe < h) throw new Error(`Bogen ${g}: ${bogen.breite}×${bogen.hoehe} statt ${b}×${h}`);
    const ziel = path.join(ZIEL, ordner);
    fs.mkdirSync(ziel, { recursive: true });
    for (const f of fs.readdirSync(ziel)) if (f.endsWith('.png')) fs.rmSync(path.join(ziel, f));
    let kb = 0;
    ids.forEach((id, i) => {
      const px = Buffer.alloc(g * g * 4), x0 = (i % SPALTEN) * g, y0 = Math.floor(i / SPALTEN) * g;
      for (let y = 0; y < g; y++) bogen.daten.copy(px, y * g * 4, ((y0 + y) * b + x0) * 4, ((y0 + y) * b + x0 + g) * 4);
      if (!px.some(v => v)) throw new Error(`Bild leer: ${id}`);
      const png = schreibPng(px, g);
      fs.writeFileSync(path.join(ziel, id + '.png'), png);
      kb += png.length / 1024;
    });
    summe += kb;
    console.log(`${g} px: ${ids.length} Bilder, ${kb.toFixed(0)} KB`);
  }
} finally {
  fs.rmSync(TMP, { recursive: true, force: true, maxRetries: 10, retryDelay: 200 });
}
console.log(`zusammen ${summe.toFixed(0)} KB`);
