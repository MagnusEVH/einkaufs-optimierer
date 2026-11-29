// scrapers/osm_stores.js
//
// Holt alle Lebensmittelmärkte, Drogerien sowie Asia-, internationale und
// Bio-Läden aus OpenStreetMap (Overpass) und schreibt sie kompakt nach
// app/assets/stores_osm.json. Regionen: ganz Rheinland-Pfalz und der
// Landkreis Vorpommern-Greifswald (Mecklenburg-Vorpommern), siehe REGIONS.
//
// Daten: © OpenStreetMap-Mitwirkende, ODbL 1.0 (Namensnennung in der Karte).
// Aufruf (etwa einmal im Monat):  node scrapers/osm_stores.js
// Option --in <datei.json>: gespeicherte Overpass-Antworten ({ regions: { rlp: …, vg: … } }) statt Abfrage.
// Option --save-raw <datei.json>: Overpass-Antworten zusätzlich in diesem Format speichern.

const fs = require('fs');
const path = require('path');

// Hauptserver zuerst; ist er ausgelastet, öffentliche Spiegel mit denselben Daten.
const OVERPASS = [
  'https://overpass-api.de/api/interpreter',
  'https://overpass.private.coffee/api/interpreter',
  'https://overpass.kumi.systems/api/interpreter',
];
const OUT = path.join(__dirname, '..', 'app', 'assets', 'stores_osm.json');

/**
 * IDs der früheren Handliste (49 Filialen, bis 2026-11-29 in rlp_stores.dart).
 * Nur noch, damit gespeicherte Einstellungen ("Meine Märkte") ihre Filiale
 * wiederfinden: gleiche Kette in < 300 m → alte ID. Viele Einträge der
 * Handliste hatten falsche Koordinaten; Quelle für alles andere ist OSM.
 */
const LEGACY_IDS = path.join(__dirname, 'data', 'legacy_store_ids.json');

/**
 * Regionen der Ladenliste. `area`: Overpass-Gebiet für die Läden,
 * `districts`: Kreisgrenzen (admin_level 6) für die Zuordnung per Punkt-in-Polygon,
 * `aldi`: welche ALDI-Firma dort gemeint ist, wenn Name und Wikidata nichts sagen.
 * Neue Region = neuer Eintrag hier; die App liest Region und Kreis aus der Liste.
 */
const REGIONS = [
  {
    key: 'rlp',
    name: 'Rheinland-Pfalz',
    area: 'area["ISO3166-2"="DE-RP"][admin_level=4]',
    districts: 'rel(area.a)["boundary"="administrative"]["admin_level"="6"]',
    aldi: 'aldi_sued',
  },
  {
    key: 'vg',
    name: 'Mecklenburg-Vorpommern',
    // Landkreis Vorpommern-Greifswald (Regionalschlüssel 13075); Greifswald ist kreisangehörig.
    area: 'area["boundary"="administrative"]["admin_level"="6"]["de:regionalschluessel"="13075"]',
    districts: 'rel["boundary"="administrative"]["admin_level"="6"]["de:regionalschluessel"="13075"]',
    aldi: 'aldi_nord',
  },
];

const ETHNIC_NAME =
  'asia|asien|china|thai|vietnam|viet|korea|japan|indisch|india|orient|türk|turk|international|afro|afrika|polsk|polski|sklep|russ|русск|mix ?markt|arab|persisch|halal|balkan|griech|italien|kaukas|ukrain|bazaar|basar';

// Bioläden sind in OSM oft Kleinläden (convenience, health_food), nicht supermarket.
const BIO_NAME = "bio ?laden|bioladen|bio ?markt|biomarkt|naturkost|reformhaus|alnatura|denn'?s";

/**
 * Zwei Abfragen je Region: Läden (out center tags) und Kreisgrenzen (out geom).
 * Getrennt, weil eine gemeinsame Abfrage für ganz RLP das Serverlimit reißt.
 * Namenssuchen in einer Zeile: jede Regex-Zeile durchsucht alle Läden des Gebiets.
 */
function queriesFor(region) {
  const shops = `[out:json][timeout:240];
${region.area}->.a;
(
  nwr["shop"="supermarket"](area.a);
  nwr["shop"="chemist"](area.a);
  nwr["shop"~"^(convenience|deli|greengrocer|frozen_food|general|food|health_food)$"]["name"~"${ETHNIC_NAME}|${BIO_NAME}",i](area.a);
  nwr["shop"~"^(convenience|deli|greengrocer|food)$"]["cuisine"](area.a);
  nwr["shop"~"^(convenience|greengrocer|general|food|health_food|farm)$"]["organic"="only"](area.a);
)->.shops;
.shops out center tags;`;
  const districts = `[out:json][timeout:240];
${region.area}->.a;
${region.districts};
out geom;`;
  return { shops, districts };
}

/** Beide Abfragen als eine (für Tests und zum Nachlesen). */
function queryFor(region) {
  const q = queriesFor(region);
  return `${q.shops}\n${q.districts}`;
}

// --- Kette erkennen -------------------------------------------------------

const ASIA = /asia|asien|china|chines|thai|vietnam|viet\b|korea|japan|indisch|india|sushi/i;
// Wortanfang beachten: "Naturkreis" enthält "turk", "Kinderbasar" enthält "basar".
const INTERNATIONAL =
  /\b(orient|türk|turk|international|afro|afrika|polsk|polski|russ|mix ?markt|arab|persisch|halal|balkan|griech|italien|portug|kaukas|ukrain)|\b(bazaar|basar|sklep)\b|русск/i;

// Offensichtlich keine Lebensmittelläden oder längst geschlossene Ketten (Prüfung 2026-11-29).
const NOT_A_SHOP = /baustelle|^ihre kette$|kinderbasar/i;
const BIO = /denn'?s|alnatura|\bbasic\b|bio ?company|\bebl\b|bio ?markt|biomarkt|naturkost|reformhaus|vollcorner|bio ?laden|bioladen/i;

/**
 * @param {object} tags OSM-Tags
 * @param {string} [aldiDefault] ALDI-Firma der Region, wenn Name und Wikidata nichts sagen
 * @returns {string|null} Kettenschlüssel wie in SupermarketChain (Dart) oder null = weglassen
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
    // Text zuerst, dann Wikidata (Q41171672 = ALDI SÜD, Q41171373 = ALDI Nord), sonst die Region
    // (RLP fast ganz ALDI SÜD, Vorpommern ganz ALDI Nord).
    if (/aldi\s*nord/i.test(label)) return 'aldi_nord';
    if (/aldi\s*s(ü|u|ue)d/i.test(label)) return 'aldi_sued';
    if (wd === 'Q41171373') return 'aldi_nord';
    if (wd === 'Q41171672') return 'aldi_sued';
    return aldiDefault;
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

// --- Landkreis per Punkt-in-Polygon ---------------------------------------

/** Gerade-Ungerade-Regel über alle Wege der Relation: braucht keine Ring-Zusammensetzung. */
function makeDistricts(rels) {
  return rels
    .filter((r) => r.tags && r.tags.name && Array.isArray(r.members))
    .map((r) => {
      const segs = [];
      let minLat = 90, maxLat = -90, minLon = 180, maxLon = -180;
      for (const m of r.members) {
        if (m.type !== 'way' || !m.geometry || (m.role !== 'outer' && m.role !== 'inner')) continue;
        for (let i = 1; i < m.geometry.length; i++) {
          const a = m.geometry[i - 1], b = m.geometry[i];
          segs.push([a.lon, a.lat, b.lon, b.lat]);
          minLat = Math.min(minLat, a.lat, b.lat); maxLat = Math.max(maxLat, a.lat, b.lat);
          minLon = Math.min(minLon, a.lon, b.lon); maxLon = Math.max(maxLon, a.lon, b.lon);
        }
      }
      return { name: cleanDistrict(r.tags.name), segs, box: [minLat, maxLat, minLon, maxLon] };
    })
    .filter((d) => d.segs.length > 0);
}

function cleanDistrict(name) {
  return name.replace(/^Landkreis\s+/i, '').replace(/^Kreis\s+/i, '').trim();
}

function inside(d, lat, lon) {
  const [minLat, maxLat, minLon, maxLon] = d.box;
  if (lat < minLat || lat > maxLat || lon < minLon || lon > maxLon) return false;
  let c = false;
  for (const [x1, y1, x2, y2] of d.segs) {
    if ((y1 > lat) !== (y2 > lat) && lon < ((x2 - x1) * (lat - y1)) / (y2 - y1) + x1) c = !c;
  }
  return c;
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

/** Märkte verschiedener Ketten in < 500 m bilden einen Cluster (ein Halt, mehrere Läden). 0 = kein Cluster. */
function assignClusters(stores) {
  const parent = stores.map((_, i) => i);
  const find = (i) => (parent[i] === i ? i : (parent[i] = find(parent[i])));
  const byLat = [...stores.keys()].sort((a, b) => stores[a].lat - stores[b].lat);
  for (let a = 0; a < byLat.length; a++) {
    for (let b = a + 1; b < byLat.length; b++) {
      const i = byLat[a], j = byLat[b];
      if (stores[j].lat - stores[i].lat > 0.0046) break; // ~510 m in Nord-Süd-Richtung
      if (meters(stores[i].lat, stores[i].lon, stores[j].lat, stores[j].lon) < 500) parent[find(i)] = find(j);
    }
  }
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

// --- Hauptteil ------------------------------------------------------------

function newStats() {
  return { total: 0, skipped: 0, duplicates: 0, legacyIdsKept: 0, noDistrict: 0, clusters: 0, byChain: {}, byRegion: {} };
}

/** Läden einer Region aus einer Overpass-Antwort: Kette, Dubletten, Landkreis. */
function collectStores(elements, region, stats) {
  const districts = makeDistricts(elements.filter((e) => e.type === 'relation' && e.tags?.boundary === 'administrative'));
  const stores = [];

  for (const e of elements) {
    if (!e.tags || !e.tags.shop) continue;
    stats.total++;
    const t = e.tags;
    const chain = classify(t, region.aldi);
    if (!chain || t.disused === 'yes' || t.opening_hours === 'closed') { stats.skipped++; continue; }
    const lat = e.lat ?? e.center?.lat;
    const lon = e.lon ?? e.center?.lon;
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
      district: '',
      hours: t.opening_hours || '',
      region: region.name,
      weight: Object.keys(t).length,
    };

    // Doppelt erfasst (Punkt + Gebäude): gleiche Kette in < 60 m, den mit mehr Angaben behalten.
    const dup = stores.findIndex((s) => s.chain === chain && meters(s.lat, s.lon, lat, lon) < 60);
    if (dup >= 0) {
      stats.duplicates++;
      if (stores[dup].weight >= store.weight) continue;
      stores.splice(dup, 1);
    }
    stores.push(store);
  }

  for (const s of stores) {
    s.district = districts.find((d) => inside(d, s.lat, s.lon))?.name || '';
    if (!s.district) stats.noDistrict++;
  }
  return stores;
}

/** Alte IDs, Sortierung, Cluster und kompakte Zeilen für alle Regionen zusammen. */
function finishRows(stores, legacy, stats) {
  // Alte IDs der Handliste übernehmen (nächster Markt gleicher Kette in < 300 m).
  const dropped = [];
  for (const c of legacy) {
    let best = null, bestD = 300;
    for (const s of stores) {
      if (s.chain !== c.chain || !s.id.startsWith('osm-')) continue;
      const d = meters(c.lat, c.lon, s.lat, s.lon);
      if (d < bestD) { bestD = d; best = s; }
    }
    if (best) { best.id = c.id; stats.legacyIdsKept++; } else dropped.push(c.id);
  }
  stats.legacyIdsDropped = dropped;

  // Gleiche OSM-ID in zwei Regionen (Laden genau auf einer Grenze) nur einmal.
  const seen = new Set();
  stores = stores.filter((s) => (seen.has(s.id) ? false : seen.add(s.id)));

  stores.sort((a, b) => a.id.localeCompare(b.id));
  const { clusterOf, count } = assignClusters(stores);
  stats.clusters = count;
  const rows = stores.map((s, i) => {
    stats.byChain[s.chain] = (stats.byChain[s.chain] || 0) + 1;
    stats.byRegion[s.region] = (stats.byRegion[s.region] || 0) + 1;
    return [s.id, s.chain, s.name, s.address, s.lat, s.lon, s.postcode, s.city, s.district, s.hours, clusterOf[i], s.region];
  });
  return { rows, stats };
}

/** Eine Region (Standard: RLP) – für Tests und den Einzelfall. */
function buildRows(elements, legacy = readLegacy(), region = REGIONS[0]) {
  const stats = newStats();
  return finishRows(collectStores(elements, region, stats), legacy, stats);
}

/** Alle Regionen: { rlp: overpassJson, vg: overpassJson }. */
function buildAll(dataByRegion, legacy = readLegacy()) {
  const stats = newStats();
  const stores = [];
  for (const region of REGIONS) {
    const data = dataByRegion[region.key];
    if (!data) throw new Error(`Overpass-Antwort für Region ${region.key} fehlt`);
    stores.push(...collectStores(data.elements || [], region, stats));
  }
  return finishRows(stores, legacy, stats);
}

async function fetchOverpass(query) {
  let last = '';
  for (let attempt = 0; attempt < 6; attempt++) {
    const url = OVERPASS[attempt % OVERPASS.length];
    try {
      const res = await fetch(url, {
        method: 'POST',
        headers: { 'Content-Type': 'application/x-www-form-urlencoded', 'User-Agent': 'einkaufs-optimierer-osm-export/1.0' },
        body: 'data=' + encodeURIComponent(query),
        signal: AbortSignal.timeout(300000), // Abfrage hat 240 s Serverlimit; hängende Spiegel nicht ewig abwarten
      });
      if (res.ok) {
        const json = await res.json();
        if (json.remark && /error|timed out/i.test(json.remark)) throw new Error(json.remark);
        return json;
      }
      last = `${res.status}: ${(await res.text()).slice(0, 200)}`;
      if (![429, 502, 503, 504].includes(res.status)) break;
    } catch (e) {
      last = String(e.message || e);
    }
    // Ausgelastet: nächster Server, nach jeder Runde länger warten.
    const wait = attempt % OVERPASS.length === OVERPASS.length - 1 ? 30000 * (attempt + 1) : 2000;
    console.error(`Overpass ${url} → ${last.split('\n')[0]}; weiter in ${wait / 1000} s`);
    await new Promise((r) => setTimeout(r, wait));
  }
  throw new Error(`Overpass nicht erreichbar: ${last}`);
}

async function main() {
  const inIdx = process.argv.indexOf('--in');
  const saveIdx = process.argv.indexOf('--save-raw');
  let raw;
  if (inIdx > 0) {
    raw = JSON.parse(fs.readFileSync(process.argv[inIdx + 1], 'utf8'));
    if (!raw.regions) raw = { regions: { rlp: raw } }; // altes Format: nur RLP
  } else {
    raw = { regions: {} };
    for (const region of REGIONS) {
      console.error(`Overpass: ${region.name} …`);
      const q = queriesFor(region);
      const shops = await fetchOverpass(q.shops);
      const districts = await fetchOverpass(q.districts);
      raw.regions[region.key] = { osm3s: shops.osm3s, elements: [...shops.elements, ...districts.elements] };
    }
  }
  if (saveIdx > 0) fs.writeFileSync(process.argv[saveIdx + 1], JSON.stringify(raw));
  const { rows, stats } = buildAll(raw.regions);
  const stamps = Object.values(raw.regions).map((d) => d.osm3s?.timestamp_osm_base).filter(Boolean).sort();
  const out = {
    source: 'OpenStreetMap (Overpass), © OpenStreetMap-Mitwirkende, ODbL 1.0',
    generated: (stamps[0] || new Date().toISOString()).slice(0, 10),
    regions: REGIONS.map((r) => r.name),
    fields: ['id', 'chain', 'name', 'address', 'lat', 'lon', 'postal_code', 'city', 'district', 'opening_hours', 'cluster', 'region'],
    rows,
  };
  fs.writeFileSync(OUT, JSON.stringify(out));
  console.log(JSON.stringify({ written: OUT, rows: rows.length, ...stats }, null, 2));
}

if (require.main === module) {
  main().catch((err) => { console.error(err); process.exit(1); });
}

const QUERY = queryFor(REGIONS[0]);

module.exports = { classify, buildRows, buildAll, makeDistricts, inside, assignClusters, queryFor, REGIONS, QUERY };
