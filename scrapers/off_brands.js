// scrapers/off_brands.js
//
// Markenliste je Warengruppe aus Open Food Facts (offene Daten, ODbL) für
// "Anpassen" in der Einkaufsliste (Produktauswahl Schritt 5 C).
//
// Ausnahme, bewusst freigegeben von Magnus am 12.12.2026: Die robots.txt von
// Open Food Facts sperrt /cgi für Bots; die Such-Schnittstelle ist aber für
// Apps gedacht. Darum nur von Hand, selten (etwa halbjährlich), gedrosselt auf
// höchstens 8 Abfragen pro Minute und mit eigenem User-Agent.
//
// Ablauf:
//   cd app && flutter test tool/off_brands/dump_groups_test.dart   (→ app/build/off_groups.json)
//   node scrapers/off_brands.js                                   (→ app/assets/brands_off.json)
//
// Ausgabe: { "_source": "...", "groups": { "Schokolade": ["Milka", "Lindt", ...] } }
// Je Warengruppe höchstens 12 Marken, die in mindestens 2 Produkten mit dem
// Suchbegriff im Namen vorkommen, häufigste zuerst.

const fs = require('fs');
const path = require('path');

const ROOT = path.join(__dirname, '..');
const GROUPS = path.join(ROOT, 'app', 'build', 'off_groups.json');
const OUT = path.join(ROOT, 'app', 'assets', 'brands_off.json');
const UA = 'EinkaufsOptimierer/1.0 (https://github.com/MagnusEVH/einkaufs-optimierer)';
const PAUSE_MS = 7500; // höchstens 8 Abfragen pro Minute
const MAX_BRANDS = 12;
const MIN_PRODUCTS = 2;

const sleep = (ms) => new Promise((ok) => setTimeout(ok, ms));

// Händlernamen sind keine Marke zum Auswählen ("Edeka", "REWE Bio", "Lidl")
const RETAILERS = /^(edeka|rewe|kaufland|penny|lidl|aldi|netto|norma|globus|real|dm|rossmann|müller|mueller|tegut|marktkauf|famila|combi|hit|budni)(?![a-zäöüß])/i;
const isRetailer = (b) => RETAILERS.test(b.trim());

// Firmennamen statt Marke ("Coca-Cola Company", "Egidio Galbani Srl")
const COMPANY = /(gmbh|\bsrl\b|\bsa\/nv\b|\bs\.a\.|\bag\b|\bcompany\b|\bservices\b|\binc\b|\bltd\b)/i;
const isCompany = (b) => COMPANY.test(b);

// Warengruppen, bei denen die Suche vor allem Fertigprodukte findet
// (Paprika → Chips, Ingwer → Tee, Öl → Fisch in Öl): keine Markenliste
const SKIP = new Set(['Paprika', 'Zucker', 'Ingwer', 'Butter', 'Gurke', 'Öl', 'Salat', 'Erdbeeren', 'Knoblauch', 'Tomaten', 'Avocado']);

/** "LINDT" → "Lindt", "dmBio" bleibt, "ben & jerry's" → "Ben & Jerry's". */
function tidyBrand(raw) {
  const b = raw.trim().replace(/\s+/g, ' ');
  if (!b) return '';
  const words = b.split(' ');
  const shouting = b === b.toUpperCase() && /[A-ZÄÖÜ]{3}/.test(b);
  const allLower = b === b.toLowerCase();
  if (!shouting && !allLower) return b;
  return words.map((w) => (w.length > 1 ? w[0].toUpperCase() + w.slice(1).toLowerCase() : w.toUpperCase())).join(' ');
}

/** Wörter eines Produktnamens, klein ("Irische Butter 250g" → irische, butter, g). */
const words = (name) => String(name || '').toLowerCase().split(/[^a-zäöüß]+/).filter(Boolean);

/**
 * Marken aus Suchtreffern zählen. Die Suche ist unscharf ("Butter" findet
 * Erdnussbutter), darum zweistufig:
 * 1. Treffer, deren Name einen Begriff als ganzes Wort enthält, bestimmen die
 *    typische Kategorie: die spezifischste, die mindestens 60 % davon haben.
 * 2. Gezählt werden die Marken aller Treffer in dieser Kategorie.
 */
function countBrands(products, terms) {
  const exact = products.filter((p) => {
    const w = words(p.product_name);
    return terms.some((t) => (t.includes(' ') ? String(p.product_name || '').toLowerCase().includes(t) : w.includes(t)));
  });
  if (exact.length < MIN_PRODUCTS) return [];
  const tagCount = new Map();
  const depth = new Map();
  for (const p of exact) {
    (p.categories_tags || []).forEach((t, i) => {
      tagCount.set(t, (tagCount.get(t) || 0) + 1);
      depth.set(t, Math.max(depth.get(t) || 0, i));
    });
  }
  const max = Math.max(0, ...tagCount.values());
  const strong = [...tagCount.entries()].filter(([, n]) => n >= Math.max(MIN_PRODUCTS, 0.6 * max));
  strong.sort((a, b) => depth.get(b[0]) - depth.get(a[0]) || b[1] - a[1]);
  const category = strong[0]?.[0];
  const pool = category ? products.filter((p) => (p.categories_tags || []).includes(category)) : exact;

  const counts = new Map();
  const display = new Map();
  for (const p of pool) {
    const brand = tidyBrand(String(p.brands || '').split(',')[0]);
    if (!brand || brand.length > 40 || isRetailer(brand) || isCompany(brand)) continue;
    const key = brand.toLowerCase();
    counts.set(key, (counts.get(key) || 0) + 1);
    if (!display.has(key)) display.set(key, brand);
  }
  return [...counts.entries()]
    .filter(([, n]) => n >= MIN_PRODUCTS)
    .sort((a, b) => b[1] - a[1])
    .slice(0, MAX_BRANDS)
    .map(([k]) => display.get(k));
}

async function search(term) {
  const url = new URL('https://de.openfoodfacts.org/cgi/search.pl');
  for (const [k, v] of Object.entries({
    search_terms: term, search_simple: '1', action: 'process', json: '1', page_size: '200',
    sort_by: 'unique_scans_n', fields: 'brands,product_name,categories_tags',
    tagtype_0: 'countries', tag_contains_0: 'contains', tag_0: 'germany',
  })) url.searchParams.set(k, v);
  const r = await fetch(url, { headers: { 'User-Agent': UA } });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
  const d = await r.json();
  return Array.isArray(d.products) ? d.products : [];
}

async function main() {
  const groups = JSON.parse(fs.readFileSync(GROUPS, 'utf8'));
  // --nachholen: nur Gruppen abfragen, die in der vorhandenen Datei fehlen
  const catchUp = process.argv.includes('--nachholen');
  const before = catchUp && fs.existsSync(OUT) ? JSON.parse(fs.readFileSync(OUT, 'utf8')).groups || {} : {};
  const out = { ...before };
  const problems = [];
  for (const [i, g] of groups.entries()) {
    if (SKIP.has(g.name)) continue;
    if (catchUp && before[g.name]) continue;
    const term = g.name.replace(/&/g, ' ').replace(/\s+/g, ' ').trim();
    const terms = [g.name, ...(g.keywords || [])].map((t) => t.toLowerCase());
    try {
      let found;
      try {
        found = await search(term);
      } catch (_) {
        await sleep(30000); // Server überlastet: einmal später noch einmal
        found = await search(term);
      }
      const brands = countBrands(found, terms);
      if (brands.length) out[g.name] = brands;
      console.log(`${i + 1}/${groups.length} ${g.name}: ${brands.join(', ') || '–'}`);
    } catch (e) {
      problems.push(`${g.name}: ${e.message}`);
      console.log(`${i + 1}/${groups.length} ${g.name}: Fehler ${e.message}`);
    }
    await sleep(PAUSE_MS);
  }
  const data = {
    _source: 'Open Food Facts (https://world.openfoodfacts.org), Open Database License (ODbL)',
    _created: new Date().toISOString().slice(0, 10),
    groups: out,
  };
  fs.writeFileSync(OUT, JSON.stringify(data, null, 1) + '\n');
  console.log(`\n${Object.keys(out).length} Warengruppen mit Marken → ${path.relative(ROOT, OUT)}`);
  if (problems.length) console.log('Probleme:\n' + problems.join('\n'));
}

/** Händlernamen aus einer vorhandenen Datei entfernen. */
function clean(data) {
  for (const [k, v] of Object.entries(data.groups || {})) {
    const kept = SKIP.has(k) ? [] : v.filter((b) => !isRetailer(b) && !isCompany(b));
    if (kept.length) data.groups[k] = kept;
    else delete data.groups[k];
  }
  return data;
}

module.exports = { tidyBrand, countBrands, clean, isRetailer, isCompany, SKIP };
if (require.main === module) main().catch((e) => { console.error(e); process.exit(1); });
