// tools/offene-preise/kompakt.mjs
//
// Zeilen aus dem Dump von Open Prices → kompakte Tagesdatei. Reine Funktionen
// ohne Abhängigkeiten (Test: backend_tests/test_offene_preise_dump.js).
//
// Übernommen werden nur Preis, Datum, Kette und Produktangaben. Nichts über
// Personen oder Belege (owner, proof_*, source), keine Filiale.

import { chainOf } from './ketten.mjs';

export const DAYS = 180;
/** Weniger brauchbare Preise = Dump kaputt oder umgebaut, dann nichts veröffentlichen. */
export const MIN_PRICES = 500;

/** Nur diese Spalten werden aus dem Dump gelesen. */
export const COLUMNS = [
  'id', 'type', 'product_code', 'price', 'price_is_discounted', 'price_per', 'currency', 'date', 'duplicate_of',
  'location_osm_name', 'location_osm_brand', 'location_osm_address_country_code',
  'product_product_name', 'product_name', 'product_brands', 'product_product_quantity', 'product_product_quantity_unit',
];

const isoDay = (v) => (v instanceof Date && !Number.isNaN(v.getTime()) ? v.toISOString().slice(0, 10) : null);

/** Ohne Steuerzeichen, gekürzt nach Zeichen (zerschneidet keine Emojis), leer = null. */
const text = (v, max) => {
  if (typeof v !== 'string') return null;
  const s = v.toWellFormed().replace(/[\u0000-\u001f\u007f]+/g, ' ').trim();
  return s ? [...s].slice(0, max).join('').trim() : null;
};

/** Eine Zeile des Dumps → Beobachtung, oder null. */
export function toObservation(r, since, until) {
  if (r.location_osm_address_country_code !== 'DE' || r.currency !== 'EUR') return null;
  if (r.duplicate_of != null) return null; // derselbe Preis, doppelt erfasst
  if (r.price_per != null && r.price_per !== 'UNIT') return null; // Kilopreis, nicht je Packung
  const ean = typeof r.product_code === 'string' ? r.product_code.trim() : '';
  if (!/^[0-9]{6,14}$/.test(ean)) return null;
  const day = isoDay(r.date);
  if (!day || day < since || day > until) return null;
  const cents = Math.round(Number(r.price) * 100);
  if (!Number.isInteger(cents) || cents < 1 || cents > 100_000) return null;
  const chain = chainOf(r.location_osm_brand, r.location_osm_name);
  const name = text(r.product_product_name, 200) ?? text(r.product_name, 200);
  if (!chain || !name) return null;
  const amount = Number(r.product_product_quantity ?? 0);
  const unit = text(r.product_product_quantity_unit, 10);
  return {
    id: Number(r.id), ean, day, cents, chain, name,
    brand: text(r.product_brands, 100),
    quantity: amount > 0 ? `${amount} ${unit ?? ''}`.trim().slice(0, 40) : null,
    discounted: r.price_is_discounted === true,
  };
}

/**
 * Kompakte Datei:
 *   products: [[ean, name, marke|null, menge|null], …]
 *   prices:   [[id, produktIndex, kettenIndex, cent, rabattiert 0|1, "JJJJ-MM-TT"], …]
 * Fest sortiert und ohne Zeitstempel: gleicher Inhalt = gleiche Datei.
 */
export function compact(rows, today) {
  const until = isoDay(today);
  const since = isoDay(new Date(Date.parse(until) - DAYS * 86_400_000));
  const obs = rows.map((r) => toObservation(r, since, until)).filter(Boolean).sort((a, b) => a.id - b.id);
  const chains = [...new Set(obs.map((o) => o.chain))].sort();
  // Angaben zum Produkt aus der neuesten Zeile
  const byEan = new Map(obs.map((o) => [o.ean, [o.ean, o.name, o.brand, o.quantity]]));
  const products = [...byEan.keys()].sort().map((ean) => byEan.get(ean));
  const productIndex = new Map(products.map((p, i) => [p[0], i]));
  const chainIndex = new Map(chains.map((c, i) => [c, i]));
  return {
    format: 1,
    source: 'Open Prices / Open Food Facts',
    license: 'ODbL-1.0',
    days: DAYS,
    chains,
    products,
    prices: obs.map((o) => [o.id, productIndex.get(o.ean), chainIndex.get(o.chain), o.cents, o.discounted ? 1 : 0, o.day]),
  };
}

export const README = `# Offene Preise für Korbster (Tagesdatei)

\`offene-preise.json\` ist ein Auszug aus Open Prices von Open Food Facts:
Deutschland, bekannte Ketten, letzte ${DAYS} Tage. Quelle:
https://huggingface.co/datasets/openfoodfacts/open-prices
(https://prices.openfoodfacts.org).

Lizenz: Open Database License (ODbL) 1.0, siehe LICENSE. Wer die Datei nutzt,
nennt „Open Prices / Open Food Facts“ und gibt Änderungen an der Datenbank
unter derselben Lizenz weiter.

Dieser Branch wird jeden Tag vollständig ersetzt (ein Commit). Erzeugt von
\`tools/offene-preise\` im Haupt-Branch. Nicht von Hand ändern.
`;

export const LICENSE = `This database is made available under the Open Database License (ODbL) v1.0:
https://opendatacommons.org/licenses/odbl/1-0/

Any rights in individual contents of the database are licensed under the
Database Contents License: https://opendatacommons.org/licenses/dbcl/1-0/

Contains information from Open Prices (https://prices.openfoodfacts.org),
Open Food Facts, which is made available under the ODbL.
`;
