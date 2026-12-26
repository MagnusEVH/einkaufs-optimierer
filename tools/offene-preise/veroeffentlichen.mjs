// tools/offene-preise/veroeffentlichen.mjs
//
// node veroeffentlichen.mjs <ordner>   (Umgebung: REMOTE = Git-Adresse)
// Ersetzt den Branch preisdaten durch genau einen Commit mit dem Inhalt des
// Ordners. Gleicher Inhalt: kein Push.

import { execFileSync } from 'node:child_process';
import { rmSync } from 'node:fs';
import { join } from 'node:path';

const BRANCH = 'preisdaten';
const dir = process.argv[2];
const remote = process.env.REMOTE;
if (!dir || !remote) {
  console.error('Aufruf: REMOTE=<git-adresse> node veroeffentlichen.mjs <ordner>');
  process.exit(2);
}
// Fehler von git nie samt Aufruf ausgeben: Die Adresse enthält das Token
const git = (...args) => {
  try {
    return execFileSync('git', args, { cwd: dir, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] }).trim();
  } catch (e) {
    console.error(`git ${args[0]} fehlgeschlagen (Code ${e.status})`);
    process.exit(1);
  }
};

rmSync(join(dir, '.git'), { recursive: true, force: true });
git('init', '-q');
git('config', 'core.autocrlf', 'false');
git('config', 'user.name', 'github-actions[bot]');
git('config', 'user.email', '41898282+github-actions[bot]@users.noreply.github.com');
git('checkout', '-q', '--orphan', BRANCH);
git('add', '-A');
git('commit', '-q', '-m', 'data: open prices (ODbL)');

const exists = git('ls-remote', remote, `refs/heads/${BRANCH}`) !== '';
if (exists) {
  git('fetch', '-q', '--depth', '1', remote, `refs/heads/${BRANCH}`);
  if (git('rev-parse', 'FETCH_HEAD^{tree}') === git('rev-parse', 'HEAD^{tree}')) {
    console.log('Unverändert, kein Push');
    process.exit(0);
  }
}
git('push', '-q', '--force', remote, `HEAD:refs/heads/${BRANCH}`);
console.log('Veröffentlicht');
