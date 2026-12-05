import { spawnSync } from 'node:child_process';
import { accessSync, constants, readdirSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const operation = process.argv[2];

function executableCandidates() {
  if (process.env.GOOSE_BIN) return [process.env.GOOSE_BIN];
  const names = process.platform === 'win32' ? ['goose.exe', 'goose'] : ['goose'];
  const candidates = process.platform === 'linux'
    ? [
        '/tmp/multifx-goose-v2026.5/goose-v2026.5-linux-x64/goose',
        '/tmp/kokizzu-goose-v2026.4/goose-v2026.4-linux-x64/goose',
      ]
    : [];
  candidates.push(path.join(os.homedir(), 'go', 'bin', names[0]));
  for (const directory of (process.env.PATH ?? '').split(path.delimiter).filter(Boolean)) {
    for (const name of names) candidates.push(path.join(directory, name));
  }
  return [...new Set(candidates)];
}

function findGoose() {
  for (const candidate of executableCandidates()) {
    try {
      accessSync(candidate, constants.X_OK);
    } catch {
      // Try the next location.
      continue;
    }
    const version = spawnSync(candidate, ['version'], { encoding: 'utf8' });
    if (version.status === 0 && /^goose\s+v/i.test(version.stdout.trim())) return candidate;
  }
  throw new Error('Goose language compiler not found; set GOOSE_BIN or add the compiler to PATH');
}

const goose = findGoose();

function invoke(args) {
  const result = spawnSync(goose, args, { cwd: root, stdio: 'inherit' });
  if (result.error) throw result.error;
  if (result.status !== 0) process.exit(result.status ?? 1);
}

function testFiles(directory) {
  const found = [];
  for (const entry of readdirSync(directory, { withFileTypes: true })) {
    const full = path.join(directory, entry.name);
    if (entry.isDirectory() && !entry.name.startsWith('.')) {
      found.push(...testFiles(full));
    } else if (entry.isFile() && entry.name.endsWith('_test.goose')) {
      found.push(path.relative(root, full));
    }
  }
  return found.sort();
}

if (operation === 'version') {
  invoke(['version']);
} else if (operation === 'format-check') {
  invoke(['format', '--check', 'goose']);
} else if (operation === 'format') {
  invoke(['format', 'goose']);
} else if (operation === 'check' || operation === 'test') {
  const directory = path.join(root, 'goose', 'tests');
  const files = testFiles(directory);
  if (files.length === 0) throw new Error('No Goose *_test.goose programs found under goose/tests');
  for (const file of files) {
    console.log(`Goose check: ${file}`);
    invoke(['check', file]);
  }
  if (operation === 'test') {
    for (const file of files) {
      console.log(`Goose run: ${file}`);
      invoke(['run', file]);
    }
  }
} else {
  throw new Error('Usage: make goose-version | goose-check | goose-test | goose-format | goose-format-check');
}
