// tools/offene-preise/umwandeln.mjs
//
// node umwandeln.mjs <prices.parquet> <ausgabeordner>
// Schreibt offene-preise.json, README.md und LICENSE.

import { mkdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { asyncBufferFromFile, parquetMetadataAsync, parquetReadObjects, parquetSchema } from 'hyparquet';
import { compressors } from 'hyparquet-compressors';
import { COLUMNS, LICENSE, MIN_PRICES, README, compact } from './kompakt.mjs';

const [input, outDir] = process.argv.slice(2);
if (!input || !outDir) {
  console.error('Aufruf: node umwandeln.mjs <prices.parquet> <ausgabeordner>');
  process.exit(2);
}

const file = await asyncBufferFromFile(input);
const metadata = await parquetMetadataAsync(file);
const present = new Set(parquetSchema(metadata).children.map((c) => c.element.name));
const missing = COLUMNS.filter((c) => !present.has(c));
if (missing.length) throw new Error(`Spalten fehlen im Dump: ${missing.join(', ')}`);

const data = compact(await parquetReadObjects({ file, metadata, compressors, columns: COLUMNS }), new Date());
if (data.prices.length < MIN_PRICES) throw new Error(`Nur ${data.prices.length} brauchbare Preise, erwartet mindestens ${MIN_PRICES}`);

const json = JSON.stringify(data);
mkdirSync(outDir, { recursive: true });
writeFileSync(join(outDir, 'offene-preise.json'), json);
writeFileSync(join(outDir, 'README.md'), README);
writeFileSync(join(outDir, 'LICENSE'), LICENSE);
console.log(`${data.prices.length} Preise, ${data.products.length} Produkte, ${data.chains.length} Ketten, ${Buffer.byteLength(json)} Byte`);
