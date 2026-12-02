// Zettel-Foto: Zeilen der Texterkennung (tesseract) zu Listentext
// (app/web/konto/scan.js, listText). Unsichere Zeilen und Krümel fallen weg.
const assert = require('assert');
const path = require('path');
const { listText, MIN_CONFIDENCE } = require(path.join(__dirname, '../app/web/konto/scan.js'));

const L = (text, confidence = 90) => ({ text, confidence });

// Gedruckte Liste: alles gut lesbar, Zeilenumbrüche und Leerraum bereinigt
assert.strictEqual(
  listText([L('Einkaufsliste\n'), L('  Milch '), L('2x  Butter'), L('500 g Erdbeeren')]),
  'Einkaufsliste\nMilch\n2x Butter\n500 g Erdbeeren',
);

// Unsichere Zeilen (Handschrift, Rauschen) weg, Grenze inklusive
assert.strictEqual(listText([L('Milch'), L('Mrlah Bnot', 20), L('Eier', MIN_CONFIDENCE)]), 'Milch\nEier');

// Krümel ohne Buchstaben oder mit kaum Buchstaben weg
assert.strictEqual(listText([L('|'), L('— —'), L('1.'), L(')/|~ M ='), L('Brot')]), 'Brot');

// Kurze Artikel mit Zahl bleiben
assert.strictEqual(listText([L('6 Eier'), L('Öl')]), '6 Eier\nÖl');

// Ohne confidence (andere Quelle) wird nicht gefiltert, leere Eingaben sind leer
assert.strictEqual(listText([{ text: 'Salz' }]), 'Salz');
assert.strictEqual(listText([]), '');
assert.strictEqual(listText(undefined), '');
assert.strictEqual(listText([null, { text: '' }]), '');

// Kästchen-Liste (echter Lauf in Chrome, tesseract 5.1.1): ☐ als I, HL, 1, 0, HJ gelesen
assert.strictEqual(
  listText(['Einkaufsliste', 'I Milch', 'HL 2x Butter', '1 500 g Erdbeeren', 'I Mehl 1,5 kg', 'I Toilettenpapier', '0 Äpfel', '6 Eier', 'HJ Spülmittel'].map((t) => L(t))),
  ['Einkaufsliste', 'Milch', '2x Butter', '500 g Erdbeeren', 'Mehl 1,5 kg', 'Toilettenpapier', 'Äpfel', '6 Eier', 'Spülmittel'].join('\n'),
);

// Ohne Kästchen: einzelne Menge vorn bleibt ("1 Melone" ist kein Kästchen)
assert.strictEqual(listText([L('Milch'), L('1 Melone'), L('Brot')]), ['Milch', '1 Melone', 'Brot'].join('\n'));

// Echter Lauf: "Zwiebeln 1 kg" kam als "Zwiebeln ı kg"
assert.strictEqual(listText([L('- Zwiebeln ı kg'), L('Mehl I kg')]), ['- Zwiebeln 1 kg', 'Mehl 1 kg'].join('\n'));
// Wörter mit I/i am Anfang bleiben
assert.strictEqual(listText([L('Ingwer'), L('Iglo Spinat')]), ['Ingwer', 'Iglo Spinat'].join('\n'));

// Echter Lauf: Kästchen drückt die Zeile ("1 Milch" 40), das Wort selbst ist sicher
const W = (text, confidence, words) => ({ text, confidence, words });
assert.strictEqual(
  listText([
    W('1 Milch', 40, [{ text: '1', confidence: 10 }, { text: 'Milch', confidence: 91 }]),
    W('Mrlah Bnot', 30, [{ text: 'Mrlah', confidence: 35 }, { text: 'Bnot', confidence: 28 }]),
    W('Brot', 90, [{ text: 'Brot', confidence: 90 }]),
  ]),
  ['1 Milch', 'Brot'].join('\n'),
);

console.log('test_zettel_scan: ok');
