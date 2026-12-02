// Datenschutzhinweis zum Ausgabenbuch (app/lib/features/profile/legal_screen.dart)
// nennt, was gespeichert wird, was das Gerät nie verlässt und was beim Löschen passiert.
const assert = require('assert');
const fs = require('fs');
const path = require('path');

const src = fs.readFileSync(path.join(__dirname, '../app/lib/features/profile/legal_screen.dart'), 'utf8');
const start = src.indexOf("'Datenschutz: Ausgaben'");
assert.ok(start > 0, 'Abschnitt "Datenschutz: Ausgaben" fehlt');
const text = src.slice(start);
for (const [needle, why] of [
  ['Bon-Positionen', 'was gespeichert wird'],
  ['Endpreis', 'was gespeichert wird'],
  ['Foto des Bons', 'Foto bleibt auf dem Gerät'],
  ['Bon-Text verlassen das Gerät nie', 'Rohtext bleibt auf dem Gerät'],
  ['siehst nur du', 'persönliches Buch privat'],
  ['alle Mitglieder der Gruppe', 'Sichtbarkeit in Gruppen'],
  ['Löschst du dein Konto', 'Löschen beim Konto'],
  ['ehemaliges Mitglied', 'Entscheidung E8'],
  ['keine Beträge und keine Produktnamen', 'Nutzungsmessung'],
]) {
  assert.ok(text.includes(needle), `Datenschutzhinweis: "${needle}" fehlt (${why})`);
}
// Gegenprobe: ein Text ohne den Abschnitt fällt durch
assert.strictEqual("const Text('Datenquellen')".indexOf("'Datenschutz: Ausgaben'"), -1);
console.log('test_legal_ausgaben: ok');
