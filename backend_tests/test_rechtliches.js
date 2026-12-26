// Impressum und Datenschutz: nie mit Platzhaltern oder echten Angaben im Repo.
const assert = require('assert');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { fuellen, PFLICHT } = require('../app/tool/legal/fuellen.js');

const web = path.join(__dirname, '../app/web');
const kopie = () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'recht-'));
  for (const s of ['impressum', 'datenschutz']) fs.cpSync(path.join(web, s), path.join(dir, s), { recursive: true });
  return dir;
};
const lies = (dir, s) => fs.readFileSync(path.join(dir, s, 'index.html'), 'utf8');
const voll = { IMPRINT_NAME: 'Test & Söhne <b>', IMPRINT_STREET: 'Testweg 1', IMPRINT_CITY: '12345 Teststadt', IMPRINT_EMAIL: 'kontakt@example.org' };

// Vollständig: gefüllt, maskiert, kein Platzhalter, optionale Teile weg
let dir = kopie();
assert.deepStrictEqual(fuellen(dir, voll), []);
for (const s of ['impressum', 'datenschutz']) {
  const t = lies(dir, s);
  assert.ok(t.includes('Test &amp; Söhne &lt;b&gt;') && t.includes('mailto:kontakt@example.org'), s);
  assert.ok(!/__|<!--/.test(t), s + ': Platzhalter übrig');
  assert.ok(!/Telefon|eBons per Mail/.test(t), s);
}
// Optionale Teile
dir = kopie();
fuellen(dir, { ...voll, IMPRINT_PHONE: '0000 123', RECEIPT_INBOX_ADDRESS: 'x@example.org' });
assert.ok(lies(dir, 'impressum').includes('Telefon: 0000 123'));
assert.ok(lies(dir, 'datenschutz').includes('eBons per Mail'));
// Fehlt eine Pflichtangabe, verschwinden beide Seiten
for (const k of PFLICHT) {
  dir = kopie();
  assert.deepStrictEqual(fuellen(dir, { ...voll, [k]: ' ' }), [k]);
  assert.ok(!fs.existsSync(path.join(dir, 'impressum')) && !fs.existsSync(path.join(dir, 'datenschutz')), k);
}
// Fristen im Text wie in der Datenbank
const sql = fs.readFileSync(path.join(__dirname, '../supabase/migrations/20261226000001_loeschfristen_und_auszug.sql'), 'utf8');
assert.match(sql, /app_events[^;]*180 days/);
assert.match(sql, /receipt_inbox[^;]*30 days/);
assert.match(sql, /community_prices[^;]*- 90/);
assert.match(sql, /purchases[^;]*90 days/);
assert.match(fs.readFileSync(path.join(__dirname, '../supabase/migrations/20261227000001_loeschfrist_protokolle.sql'), 'utf8'), /offer_melder_runs[^;]*30 days/);
console.log('✅ test_rechtliches: Impressum und Datenschutz');
