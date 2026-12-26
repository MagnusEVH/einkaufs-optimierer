// Die App lädt Schriften, Texterkennung und PDF-Leser vom eigenen Server.
// Wächter: kein Google- oder jsDelivr-Aufruf in app/web, alle Dateien da.
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const web = path.join(__dirname, '../app/web');

const files = (dir) => fs.readdirSync(dir, { withFileTypes: true }).flatMap((e) => {
  const p = path.join(dir, e.name);
  if (e.isDirectory()) return e.name === 'vendor' || e.name === 'fonts' ? [] : files(p);
  return /\.(html|js)$/.test(e.name) ? [p] : [];
});
for (const f of files(web)) {
  const hit = fs.readFileSync(f, 'utf8').match(/https?:\/\/[\w.-]*(gstatic|googleapis|jsdelivr|unpkg|cdnjs)[\w./-]*/);
  assert.ok(!hit, `${path.relative(web, f)} lädt von ${hit && hit[0]}`);
}
for (const p of require('../app/tool/web_fonts/liste.json')) assert.ok(fs.existsSync(path.join(web, 'fonts', p)), 'Schrift fehlt: ' + p);
for (const p of ['tesseract/tesseract.min.js', 'tesseract/worker.min.js', 'tesseract/tesseract-core-simd-lstm.wasm.js',
  'tesseract/tesseract-core-lstm.wasm.js', 'tesseract/deu.traineddata.gz', 'pdfjs/pdf.min.js', 'pdfjs/pdf.worker.min.js']) {
  assert.ok(fs.existsSync(path.join(web, 'vendor', p)), 'fehlt: ' + p);
}
assert.match(fs.readFileSync(path.join(web, 'flutter_bootstrap.js'), 'utf8'), /fontFallbackBaseUrl: 'fonts\/'/);
assert.match(fs.readFileSync(path.join(__dirname, '../.github/workflows/deploy_gh_pages.yml'), 'utf8'), /--no-web-resources-cdn/);
console.log('✅ test_eigene_dateien: alles vom eigenen Server');
