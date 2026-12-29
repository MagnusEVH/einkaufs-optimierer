// Service Worker: Nur Dateien mit fester Version kommen zuerst aus dem Cache.
// assets/fonts/ (Symbolschrift) ist nach jedem Bau anders: erst Netz.
'use strict';
const assert = require('assert');
const fs = require('fs');
const path = require('path');

const sw = fs.readFileSync(path.join(__dirname, '../app/web/sw.js'), 'utf8');
const fixed = new RegExp(sw.match(/const FIXED = \/(.+)\/;/)[1]);
const base = '/einkaufs-optimierer';
for (const p of ['/fonts/notosans/v37/x.woff2', '/vendor/tesseract/worker.js']) assert.ok(fixed.test(base + p), p);
for (const p of ['/assets/fonts/MaterialIcons-Regular.otf', '/assets/assets/fonts/Fredoka.ttf', '/main.dart.wasm']) {
  assert.ok(!fixed.test(base + p), p);
}
console.log('test_sw_cache: ok');
