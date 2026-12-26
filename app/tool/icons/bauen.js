// Baut die Nudel-Icons aus nudeln.js: node app/tool/icons/bauen.js
const fs = require('fs'), path = require('path'), os = require('os'), { execFileSync } = require('child_process');
const CHROME = process.env.CHROME || 'C:/Program Files (x86)/Google/Chrome/Application/chrome.exe';
const TMP = fs.mkdtempSync(path.join(os.tmpdir(), 'icons-')), ZIEL = path.join(__dirname, '../../assets/item_icons');
for (const [name, inhalt] of Object.entries(require('./nudeln.js'))) {
  for (const [n, g] of [['', 48], ['2.0x/', 96], ['3.0x/', 144]]) {
    const s = path.join(TMP, 'b.html');
    fs.writeFileSync(s, `<!doctype html><style>*{margin:0}svg{display:block}</style><svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="${g}" height="${g}">${inhalt}</svg>`);
    fs.mkdirSync(path.join(ZIEL, n), { recursive: true });
    execFileSync(CHROME, ['--headless=new', '--hide-scrollbars', '--force-device-scale-factor=1', '--default-background-color=00000000', `--user-data-dir=${path.join(TMP, 'p')}`,
      `--window-size=${g},${g}`, `--screenshot=${path.join(ZIEL, n, name + '.png')}`, 'file:///' + s.replace(/\\/g, '/')], { stdio: 'ignore' });
  }
}
fs.rmSync(TMP, { recursive: true, force: true });
