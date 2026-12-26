// scrapers/osm_stores.js
//
// Holt alle Lebensmittelmärkte, Drogerien sowie Asia-, internationale und
// Bio-Läden in ganz Deutschland aus OpenStreetMap (Overpass) und schreibt sie
// als Kacheln nach app/assets/stores/ (eine Datei je 0,5° × 0,5°, dazu
// index.json). Die App lädt nur die Kacheln im sichtbaren Kartenausschnitt.
//
// Daten: © OpenStreetMap-Mitwirkende, ODbL 1.0 (Namensnennung in der Karte).
// Aufruf (etwa einmal im Monat):  node scrapers/osm_stores.js --raw-dir <ordner>
// Option --raw-dir <ordner>: Overpass-Antwort je Bundesland dort speichern;
//   liegt sie schon da, wird sie wiederverwendet (Abbruch → einfach neu starten).
// Option --only DE-RP,DE-SL: nur diese Bundesländer abfragen (zum Testen; schreibt keine Kacheln).

const fs = require('fs');
const path = require('path');

// Hauptserver zuerst; ist er ausgelastet, öffentliche Spiegel mit denselben Daten.
const OVERPASS = [
  'https://overpass-api.de/api/interpreter',
  'https://overpass.private.coffee/api/interpreter',
  'https://overpass.kumi.systems/api/interpreter',
];
const OUT_DIR = path.join(__dirname, '..', 'app', 'assets', 'stores');

/** Kantenlänge einer Kachel in Grad (Breite und Länge). Muss zu StoreDirectory.tileDeg passen. */
const TILE_DEG = 0.5;

/** Spalten jeder Kachel-Zeile (gleich in allen Kacheln, steht auch in index.json). */
const FIELDS = ['id', 'chain', 'name', 'address', 'lat', 'lon', 'postal_code', 'city', 'opening_hours', 'cluster', 'region', 'size'];

/**
 * IDs der früheren Handliste (49 Filialen, bis 2026-11-29 in rlp_stores.dart).
 * Nur noch, damit gespeicherte Einstellungen ("Meine Märkte") ihre Filiale
 * wiederfinden: gleiche Kette in < 300 m → alte ID. Quelle für alles andere ist OSM.
 */
const LEGACY_IDS = path.join(__dirname, 'data', 'legacy_store_ids.json');

/**
 * Bundesländer. `aldi`: welche ALDI-Firma dort gemeint ist, wenn Name und
 * Wikidata nichts sagen. In NRW und Hessen verläuft die Grenze mitten durchs
 * Land (null): dort entscheiden die nächsten eindeutig erkannten ALDI-Filialen.
 */
const REGIONS = [
  { key: 'DE-SH', name: 'Schleswig-Holstein', aldi: 'aldi_nord' },
  { key: 'DE-HH', name: 'Hamburg', aldi: 'aldi_nord' },
  { key: 'DE-HB', name: 'Bremen', aldi: 'aldi_nord' },
  { key: 'DE-NI', name: 'Niedersachsen', aldi: 'aldi_nord' },
  { key: 'DE-NW', name: 'Nordrhein-Westfalen', aldi: null },
  { key: 'DE-HE', name: 'Hessen', aldi: null },
  { key: 'DE-RP', name: 'Rheinland-Pfalz', aldi: 'aldi_sued' },
  { key: 'DE-SL', name: 'Saarland', aldi: 'aldi_sued' },
  { key: 'DE-BW', name: 'Baden-Württemberg', aldi: 'aldi_sued' },
  { key: 'DE-BY', name: 'Bayern', aldi: 'aldi_sued' },
  { key: 'DE-BE', name: 'Berlin', aldi: 'aldi_nord' },
  { key: 'DE-BB', name: 'Brandenburg', aldi: 'aldi_nord' },
  { key: 'DE-MV', name: 'Mecklenburg-Vorpommern', aldi: 'aldi_nord' },
  { key: 'DE-SN', name: 'Sachsen', aldi: 'aldi_nord' },
  { key: 'DE-ST', name: 'Sachsen-Anhalt', aldi: 'aldi_nord' },
  { key: 'DE-TH', name: 'Thüringen', aldi: 'aldi_nord' },
];

const ETHNIC_NAME =
  'asia|asien|china|thai|vietnam|viet|korea|japan|indisch|india|orient|türk|turk|international|afro|afrika|polsk|polski|sklep|russ|русск|mix ?markt|arab|persisch|halal|balkan|griech|italien|kaukas|ukrain|bazaar|basar';

// Bioläden sind in OSM oft Kleinläden (convenience, health_food), nicht supermarket.
const BIO_NAME = "bio ?laden|bioladen|bio ?markt|biomarkt|naturkost|reformhaus|alnatura|denn'?s";

/**
 * Eine Abfrage je Bundesland. Punkte mit Koordinaten (out), Gebäude/Flächen nur
 * mit Tags und Umrissbox (out tags bb): Die Box ergibt Mittelpunkt und Größe.
 * Namenssuchen in einer Zeile: jede Regex-Zeile durchsucht alle Läden des Gebiets.
 */
function queryFor(region) {
  return `[out:json][timeout:600][maxsize:1073741824];
area["ISO3166-2"="${region.key}"][admin_level=4]->.a;
(
  nwr["shop"="supermarket"](area.a);
  nwr["shop"="chemist"](area.a);
  nwr["shop"~"^(convenience|deli|greengrocer|frozen_food|general|food|health_food)$"]["name"~"${ETHNIC_NAME}|${BIO_NAME}",i](area.a);
  nwr["shop"~"^(convenience|deli|greengrocer|food)$"]["cuisine"](area.a);
  nwr["shop"~"^(convenience|greengrocer|general|food|health_food|farm)$"]["organic"="only"](area.a);
)->.shops;
node.shops->.n;
.n out;
(way.shops; rel.shops;)->.w;
.w out tags bb;`;
}

// --- Kette erkennen -------------------------------------------------------

const ASIA = /asia|asien|china|chines|thai|vietnam|viet\b|korea|japan|indisch|india|sushi/i;
// Wortanfang beachten: "Naturkreis" enthält "turk", "Kinderbasar" enthält "basar".
const INTERNATIONAL =
  /\b(orient|türk|turk|international|afro|afrika|polsk|polski|russ|mix ?markt|arab|persisch|halal|balkan|griech|italien|portug|kaukas|ukrain)|\b(bazaar|basar|sklep)\b|русск/i;

// Offensichtlich keine Lebensmittelläden oder längst geschlossene Ketten (Prüfung 2026-11-29).
const NOT_A_SHOP = /baustelle|^ihre kette$|kinderbasar/i;
const BIO = /denn'?s|alnatura|\bbasic\b|bio ?company|\bebl\b|bio ?markt|biomarkt|naturkost|reformhaus|vollcorner|bio ?laden|bioladen/i;

/** Platzhalter, solange eine ALDI-Filiale weder Nord noch Süd zugeordnet ist (siehe resolveAldi). */
const ALDI_UNKNOWN = 'aldi?';

/**
 * @param {object} tags OSM-Tags
 * @param {string|null} [aldiDefault] ALDI-Firma der Region, wenn Name und Wikidata nichts sagen
 * @returns {string|null} Kettenschlüssel wie in SupermarketChain (Dart), ALDI_UNKNOWN oder null = weglassen
 */
function classify(tags, aldiDefault = 'aldi_sued') {
  const shop = tags.shop;
  const label = `${tags.brand || ''} ${tags.name || ''}`.trim();
  const wd = tags['brand:wikidata'] || '';
  const cuisine = (tags.cuisine || '').toLowerCase();
  if (!label && !cuisine) return null;
  if (NOT_A_SHOP.test((tags.name || '').trim())) return null;

  if (/\blidl\b/i.test(label)) return 'lidl';
  if (/aldi/i.test(label)) {
    // Text zuerst, dann Wikidata (Q41171672 = ALDI SÜD, Q41171373 = ALDI Nord), sonst die Region.
    if (/aldi\s*nord/i.test(label)) return 'aldi_nord';
    if (/aldi\s*s(ü|u|ue)d/i.test(label)) return 'aldi_sued';
    if (wd === 'Q41171373') return 'aldi_nord';
    if (wd === 'Q41171672') return 'aldi_sued';
    return aldiDefault || ALDI_UNKNOWN;
  }
  if (/\bpenny\b/i.test(label)) return 'penny';
  if (/\bnetto\b/i.test(label)) return wd === 'Q552652' ? 'other' : 'netto'; // Netto ApS (Scottie) ist eine andere Firma
  if (/\brewe\b/i.test(label)) return 'rewe';
  if (/kaufland/i.test(label)) return 'kaufland';
  if (/\bnorma\b/i.test(label)) return 'norma';
  if (/globus/i.test(label) && !/baumarkt/i.test(label)) return 'globus';
  if (/edeka|\be[- ]?center\b|marktkauf|\bdiska\b|nah ?& ?gut/i.test(label)) return 'edeka';
  if (/\bdm\b|dm-drogerie/i.test(label)) return 'dm';
  if (/rossmann/i.test(label)) return 'rossmann';
  if (/müller|mueller/i.test(label) && shop === 'chemist') return 'mueller';
  if (BIO.test(label) || tags.organic === 'only') return 'bio';
  if (ASIA.test(label) || /asian|chinese|thai|vietnamese|korean|japanese|indian/.test(cuisine)) return 'asia';
  if (INTERNATIONAL.test(label) || /turkish|oriental|arab|polish|russian|african|greek|italian|balkan|persian/.test(cuisine)) {
    return 'international';
  }
  // Drogerien ohne bekannte Kette (Parfümerien, Sanitätshäuser …) und
  // kleine Läden ohne Asia/International-Bezug weglassen.
  if (shop !== 'supermarket') return null;
  if (!tags.name) return null;
  return 'other';
}

// --- Ladengröße -----------------------------------------------------------

// Große Formate (SB-Warenhaus, Verbrauchermarkt) und kleine (Stadt-/Nahversorger) am Namen.
const LARGE_NAME = /\be[- ]?center\b|marktkauf|rewe center|\breal\b|hit ultra|famila|v-markt|toom/i;
const SMALL_NAME = /nahkauf|rewe to go|to go\b|xpress|\bnah ?& ?gut|\bnah und gut|kiosk|späti|spätkauf|tankstelle|bahnhof|cap[- ]markt|dorfladen|hofladen/i;
const LARGE_CHAINS = new Set(['kaufland', 'globus']);

/**
 * Ladengröße L / M / S, '' = unbekannt (die App behandelt das wie M).
 * Quelle: Format im Namen, Kette, Ladentyp; sonst die Umrissbox des Gebäudes
 * (nur wenn der Laden als Gebäude erfasst ist). Die Box ist größer als die
 * Grundfläche, darum großzügige Schwellen. Keine Verkaufsfläche aus OSM.
 * @param {object} tags OSM-Tags
 * @param {string} chain Kettenschlüssel
 * @param {number|null} boxM2 Fläche der Umrissbox in m² (null = Punkt)
 */
function sizeOf(tags, chain, boxM2) {
  const label = `${tags.brand || ''} ${tags.name || ''}`;
  if (LARGE_CHAINS.has(chain) || LARGE_NAME.test(label)) return 'L';
  if (SMALL_NAME.test(label)) return 'S';
  if (tags.shop && tags.shop !== 'supermarket' && tags.shop !== 'chemist') return 'S'; // Kleinläden (convenience, deli …)
  if (boxM2 != null && tags.building && boxM2 < 60000) {
    if (boxM2 >= 7000) return 'L';
    if (boxM2 < 700) return 'S';
    return 'M';
  }
  return '';
}

/** Fläche einer Overpass-Umrissbox in m² (flache Näherung, reicht für Größenklassen). */
function boxArea(b) {
  if (!b) return null;
  const midLat = ((b.minlat + b.maxlat) / 2) * (Math.PI / 180);
  return (b.maxlat - b.minlat) * 111320 * (b.maxlon - b.minlon) * 111320 * Math.cos(midLat);
}

// --- Hilfen ---------------------------------------------------------------

function meters(lat1, lon1, lat2, lon2) {
  const r = 6371000, rad = Math.PI / 180;
  const dLat = (lat2 - lat1) * rad, dLon = (lon2 - lon1) * rad;
  const a = Math.sin(dLat / 2) ** 2 + Math.cos(lat1 * rad) * Math.cos(lat2 * rad) * Math.sin(dLon / 2) ** 2;
  return 2 * r * Math.asin(Math.sqrt(a));
}

function readLegacy() {
  if (!fs.existsSync(LEGACY_IDS)) return [];
  return JSON.parse(fs.readFileSync(LEGACY_IDS, 'utf8'));
}

/** Gitter für Nachbarsuchen (Zelle ~ 0,01°, etwa 1 km). */
function gridIndex(stores, cell = 0.01) {
  const map = new Map();
  const key = (la, lo) => `${Math.floor(la / cell)}:${Math.floor(lo / cell)}`;
  stores.forEach((s, i) => {
    const k = key(s.lat, s.lon);
    if (!map.has(k)) map.set(k, []);
    map.get(k).push(i);
  });
  return {
    near(lat, lon, rings = 1) {
      const out = [];
      const y = Math.floor(lat / cell), x = Math.floor(lon / cell);
      for (let dy = -rings; dy <= rings; dy++) for (let dx = -rings; dx <= rings; dx++) {
        const l = map.get(`${y + dy}:${x + dx}`);
        if (l) out.push(...l);
      }
      return out;
    },
  };
}

/** Märkte verschiedener Ketten in < 500 m bilden einen Cluster (ein Halt, mehrere Läden). 0 = kein Cluster. */
function assignClusters(stores) {
  const parent = stores.map((_, i) => i);
  const find = (i) => (parent[i] === i ? i : (parent[i] = find(parent[i])));
  const grid = gridIndex(stores);
  stores.forEach((s, i) => {
    for (const j of grid.near(s.lat, s.lon)) {
      if (j <= i) continue;
      if (meters(s.lat, s.lon, stores[j].lat, stores[j].lon) < 500) parent[find(i)] = find(j);
    }
  });
  const groups = new Map();
  stores.forEach((_, i) => {
    const r = find(i);
    if (!groups.has(r)) groups.set(r, []);
    groups.get(r).push(i);
  });
  const clusterOf = new Array(stores.length).fill(0);
  let n = 0;
  const ordered = [...groups.values()].sort((a, b) => stores[a[0]].id.localeCompare(stores[b[0]].id));
  for (const members of ordered) {
    if (new Set(members.map((i) => stores[i].chain)).size < 2) continue;
    n++;
    for (const i of members) clusterOf[i] = n;
  }
  return { clusterOf, count: n };
}

/**
 * ALDI ohne Angabe in NRW und Hessen: Mehrheit der 7 nächsten eindeutig
 * erkannten ALDI-Filialen (die Grenze Nord/Süd ist eine Linie quer durchs Land).
 */
function resolveAldi(stores, stats) {
  const known = stores.filter((s) => s.chain === 'aldi_nord' || s.chain === 'aldi_sued');
  for (const s of stores) {
    if (s.chain !== ALDI_UNKNOWN) continue;
    const nearest = known
      .map((k) => ({ k, d: Math.abs(k.lat - s.lat) + Math.abs(k.lon - s.lon) }))
      .sort((a, b) => a.d - b.d)
      .slice(0, 7);
    const nord = nearest.filter((x) => x.k.chain === 'aldi_nord').length;
    s.chain = nord * 2 > nearest.length ? 'aldi_nord' : 'aldi_sued';
    stats.aldiByNeighbours++;
  }
}

// --- Hauptteil ------------------------------------------------------------

function newStats() {
  return { total: 0, skipped: 0, duplicates: 0, legacyIdsKept: 0, clusters: 0, aldiByNeighbours: 0, bySize: {}, byChain: {}, byRegion: {} };
}

/** Läden eines Bundeslands aus einer Overpass-Antwort: Kette, Größe, Dubletten. */
function collectStores(elements, region, stats) {
  const stores = [];
  const grid = new Map(); // Dubletten-Suche: chain + Zelle ~ 100 m
  const cellKey = (chain, la, lo) => `${chain}:${Math.floor(la / 0.001)}:${Math.floor(lo / 0.001)}`;

  for (const e of elements) {
    if (!e.tags || !e.tags.shop) continue;
    stats.total++;
    const t = e.tags;
    const chain = classify(t, region.aldi);
    if (!chain || t.disused === 'yes' || t.opening_hours === 'closed') { stats.skipped++; continue; }
    const b = e.bounds;
    const lat = e.lat ?? e.center?.lat ?? (b ? (b.minlat + b.maxlat) / 2 : null);
    const lon = e.lon ?? e.center?.lon ?? (b ? (b.minlon + b.maxlon) / 2 : null);
    if (lat == null || lon == null) { stats.skipped++; continue; }

    const street = [t['addr:street'], t['addr:housenumber']].filter(Boolean).join(' ');
    const city = t['addr:city'] || t['addr:place'] || '';
    const postcode = t['addr:postcode'] || '';
    const store = {
      id: `osm-${e.type[0]}${e.id}`,
      chain,
      name: (t.name || t.brand || '').trim(),
      address: [street, [postcode, city].filter(Boolean).join(' ')].filter(Boolean).join(', '),
      lat: Math.round(lat * 1e6) / 1e6,
      lon: Math.round(lon * 1e6) / 1e6,
      postcode,
      city,
      hours: t.opening_hours || '',
      region: region.name,
      size: sizeOf(t, chain, boxArea(b)),
      weight: Object.keys(t).length,
    };

    // Doppelt erfasst (Punkt + Gebäude): gleiche Kette in < 60 m, den mit mehr Angaben behalten.
    let dup = null;
    const y = Math.floor(lat / 0.001), x = Math.floor(lon / 0.001);
    for (let dy = -1; dy <= 1 && !dup; dy++) for (let dx = -1; dx <= 1 && !dup; dx++) {
      for (const s of grid.get(`${chain}:${y + dy}:${x + dx}`) || []) {
        if (!s.dropped && meters(s.lat, s.lon, lat, lon) < 60) { dup = s; break; }
      }
    }
    if (dup) {
      stats.duplicates++;
      if (dup.weight >= store.weight) {
        if (!dup.size && store.size) dup.size = store.size;
        continue;
      }
      dup.dropped = true;
      if (!store.size && dup.size) store.size = dup.size;
    }
    const k = cellKey(chain, lat, lon);
    if (!grid.has(k)) grid.set(k, []);
    grid.get(k).push(store);
    stores.push(store);
  }
  return stores.filter((s) => !s.dropped);
}

/** ALDI, alte IDs, Sortierung, Cluster und kompakte Zeilen für alle Bundesländer zusammen. */
function finishRows(stores, legacy, stats) {
  resolveAldi(stores, stats);

  // Alte IDs der Handliste übernehmen (nächster Markt gleicher Kette in < 300 m).
  const dropped = [];
  for (const c of legacy) {
    let best = null, bestD = 300;
    for (const s of stores) {
      if (s.chain !== c.chain || !s.id.startsWith('osm-')) continue;
      if (Math.abs(s.lat - c.lat) > 0.01 || Math.abs(s.lon - c.lon) > 0.01) continue;
      const d = meters(c.lat, c.lon, s.lat, s.lon);
      if (d < bestD) { bestD = d; best = s; }
    }
    if (best) { best.id = c.id; stats.legacyIdsKept++; } else dropped.push(c.id);
  }
  stats.legacyIdsDropped = dropped;

  // Gleiche OSM-ID in zwei Bundesländern (Laden genau auf der Grenze) nur einmal.
  const seen = new Set();
  stores = stores.filter((s) => (seen.has(s.id) ? false : seen.add(s.id)));

  stores.sort((a, b) => a.id.localeCompare(b.id));
  const { clusterOf, count } = assignClusters(stores);
  stats.clusters = count;
  const rows = stores.map((s, i) => {
    stats.byChain[s.chain] = (stats.byChain[s.chain] || 0) + 1;
    stats.byRegion[s.region] = (stats.byRegion[s.region] || 0) + 1;
    stats.bySize[s.size || '?'] = (stats.bySize[s.size || '?'] || 0) + 1;
    return [s.id, s.chain, s.name, s.address, s.lat, s.lon, s.postcode, s.city, s.hours, clusterOf[i], s.region, s.size];
  });
  return { rows, stats };
}

/** Ein Bundesland (Standard: RLP) – für Tests und den Einzelfall. */
function buildRows(elements, legacy = readLegacy(), region = REGIONS.find((r) => r.key === 'DE-RP')) {
  const stats = newStats();
  return finishRows(collectStores(elements, region, stats), legacy, stats);
}

/** Mehrere Bundesländer: { 'DE-RP': overpassJson, … }. Ohne `partial` müssen alle da sein. */
function buildAll(dataByRegion, legacy = readLegacy(), { partial = false } = {}) {
  const stats = newStats();
  const stores = [];
  for (const region of REGIONS) {
    const data = dataByRegion[region.key];
    if (!data) {
      if (partial) continue;
      throw new Error(`Overpass-Antwort für ${region.key} fehlt`);
    }
    stores.push(...collectStores(data.elements || [], region, stats));
  }
  return finishRows(stores, legacy, stats);
}

/** Kachelschlüssel wie in der App: "<floor(lat/0,5)>_<floor(lon/0,5)>". */
function tileKey(lat, lon) {
  return `${Math.floor(lat / TILE_DEG)}_${Math.floor(lon / TILE_DEG)}`;
}

/** Zeilen auf Kacheln verteilen: { key: rows }. */
function splitTiles(rows) {
  const iLat = FIELDS.indexOf('lat'), iLon = FIELDS.indexOf('lon');
  const tiles = {};
  for (const r of rows) {
    const k = tileKey(r[iLat], r[iLon]);
    (tiles[k] ||= []).push(r);
  }
  return tiles;
}

/** Kacheln und index.json schreiben; alte Kacheln vorher entfernen. */
function writeTiles(rows, generated, outDir = OUT_DIR) {
  fs.mkdirSync(outDir, { recursive: true });
  for (const f of fs.readdirSync(outDir)) if (f.endsWith('.json')) fs.unlinkSync(path.join(outDir, f));
  const tiles = splitTiles(rows);
  const counts = {};
  for (const [k, r] of Object.entries(tiles).sort()) {
    fs.writeFileSync(path.join(outDir, `${k}.json`), JSON.stringify({ rows: r }));
    counts[k] = r.length;
  }
  const index = {
    source: 'OpenStreetMap (Overpass), © OpenStreetMap-Mitwirkende, ODbL 1.0',
    generated,
    tileDeg: TILE_DEG,
    regions: REGIONS.map((r) => r.name),
    fields: FIELDS,
    tiles: counts,
  };
  fs.writeFileSync(path.join(outDir, 'index.json'), JSON.stringify(index));
  return index;
}

async function fetchOverpass(query) {
  let last = '';
  for (let attempt = 0; attempt < 9; attempt++) {
    const url = OVERPASS[attempt % OVERPASS.length];
    try {
      const res = await fetch(url, {
        method: 'POST',
        headers: { 'Content-Type': 'application/x-www-form-urlencoded', 'User-Agent': 'einkaufs-optimierer-osm-export/1.0' },
        body: 'data=' + encodeURIComponent(query),
        signal: AbortSignal.timeout(660000), // Abfrage hat 600 s Serverlimit; hängende Spiegel nicht ewig abwarten
      });
      if (res.ok) {
        const json = await res.json();
        if (json.remark && /error|timed out|out of memory/i.test(json.remark)) throw new Error(json.remark);
        return json;
      }
      last = `${res.status}: ${(await res.text()).slice(0, 200)}`;
      if (![429, 502, 503, 504].includes(res.status)) break;
    } catch (e) {
      last = String(e.message || e);
    }
    // Ausgelastet: nächster Server, nach jeder Runde länger warten.
    const wait = attempt % OVERPASS.length === OVERPASS.length - 1 ? 30000 * (attempt + 1) : 5000;
    console.error(`Overpass ${url} → ${last.split('\n')[0]}; weiter in ${wait / 1000} s`);
    await new Promise((r) => setTimeout(r, wait));
  }
  throw new Error(`Overpass nicht erreichbar: ${last}`);
}

function argValue(name) {
  const i = process.argv.indexOf(name);
  return i > 0 ? process.argv[i + 1] : null;
}

async function main() {
  const rawDir = argValue('--raw-dir');
  const only = argValue('--only')?.split(',');
  if (rawDir) fs.mkdirSync(rawDir, { recursive: true });
  const raw = {};
  for (const region of REGIONS) {
    if (only && !only.includes(region.key)) continue;
    const file = rawDir && path.join(rawDir, `${region.key}.json`);
    if (file && fs.existsSync(file)) {
      raw[region.key] = JSON.parse(fs.readFileSync(file, 'utf8'));
      console.error(`${region.name}: aus ${file}`);
      continue;
    }
    console.error(`Overpass: ${region.name} …`);
    const json = await fetchOverpass(queryFor(region));
    raw[region.key] = { osm3s: json.osm3s, elements: json.elements };
    if (file) fs.writeFileSync(file, JSON.stringify(raw[region.key]));
    console.error(`  ${json.elements.length} Elemente`);
  }
  const { rows, stats } = buildAll(raw, readLegacy(), { partial: !!only });
  const stamps = Object.values(raw).map((d) => d.osm3s?.timestamp_osm_base).filter(Boolean).sort();
  const generated = (stamps[0] || new Date().toISOString()).slice(0, 10);
  if (only) {
    console.log(JSON.stringify({ rows: rows.length, note: '--only: keine Kacheln geschrieben', ...stats }, null, 2));
    return;
  }
  const index = writeTiles(rows, generated);
  console.log(JSON.stringify({ written: OUT_DIR, rows: rows.length, tiles: Object.keys(index.tiles).length, ...stats }, null, 2));
}

if (require.main === module) {
  main().catch((err) => { console.error(err); process.exit(1); });
}

module.exports = {
  classify, sizeOf, boxArea, buildRows, buildAll, assignClusters, resolveAldi, queryFor, tileKey, splitTiles, writeTiles,
  REGIONS, FIELDS, TILE_DEG, ALDI_UNKNOWN,
};
