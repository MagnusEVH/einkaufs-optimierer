// tools/offene-preise/ketten.mjs
//
// Laden (OSM-Marke und -Name) → unsere Kettenkennung. Einzige Stelle für diese
// Regeln: Die Funktion offene-preise bekommt nur noch fertige Kennungen.

/** OSM-Marke/-Name des Ladens → Kettenkennung, sonst null. */
export function chainOf(brand, name) {
  const s = `${typeof brand === 'string' ? brand : ''} ${typeof name === 'string' ? name : ''}`
    .toLowerCase()
    .replace(/ü/g, 'ue')
    .replace(/ä/g, 'ae')
    .replace(/ö/g, 'oe');
  if (/\baldi\s*(sued|süd)/.test(s)) return 'aldi_sued';
  if (/\baldi\s*nord/.test(s)) return 'aldi_nord';
  if (/\blidl\b/.test(s)) return 'lidl';
  if (/\brewe\b/.test(s)) return 'rewe';
  if (/\bedeka\b|\bmarktkauf\b/.test(s)) return 'edeka';
  if (/\bkaufland\b/.test(s)) return 'kaufland';
  if (/\bpenny\b/.test(s)) return 'penny';
  if (/\bnetto\b/.test(s)) return 'netto';
  if (/\bnorma\b/.test(s)) return 'norma';
  if (/\bglobus\b/.test(s)) return 'globus';
  if (/\brossmann\b/.test(s)) return 'rossmann';
  if (/\bmueller\b/.test(s)) return 'mueller';
  if (/(^|\s)dm(\s|-|$)/.test(s)) return 'dm';
  if (/\bdenn'?s\b|\balnatura\b|\bbio company\b|\bbasic\b/.test(s)) return 'bio';
  return null;
}
