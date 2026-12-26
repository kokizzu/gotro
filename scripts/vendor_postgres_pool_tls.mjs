import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';

const sourceArgument = process.env.TLS_SOURCE;
const source = path.resolve(sourceArgument ?? '');
const operation = process.argv[2] ?? 'plan';
const target = path.resolve('D/Pg/PgPoolTLS');
const upstream = 'git@github.com:kaitk/goose-tls.git';
const sourceCommit = 'b7cc745a3f2eb782c18698a082a1526526cc19fb';
const licenseCommit = '22117e62e8efa1a53d8e6ba362aeb1e209c740d5';
const upstreamFiles = [
  'CMakeLists.txt',
  'cmake/openssl.cmake',
  'hello.goose',
  'server.goose',
  'shim/crypto.c',
  'shim/server.c',
  'shim/tls.c',
  'shim/tls.h',
  'tls.build',
  'tls.goose',
  'wire.goose',
];
const licenseFiles = ['LICENSE-APACHE', 'LICENSE-MIT'];
const replaceOnce = (text, before, after, description) => {
  const at = text.indexOf(before);
  if (at < 0 || text.indexOf(before, at + before.length) >= 0) {
    throw new Error(`Expected one pinned upstream occurrence for ${description}.`);
  }
  return `${text.slice(0, at)}${after}${text.slice(at + before.length)}`;
};

if (!sourceArgument) {
  throw new Error('Set TLS_SOURCE to the reviewed goose-tls clone path.');
}
if (!['plan', 'apply', 'verify'].includes(operation)) throw new Error(`Unknown operation: ${operation}`);

const git = (...args) => execFileSync('git', ['-C', source, ...args], { encoding: 'utf8' }).trim();
const actualRemote = git('remote', 'get-url', 'origin');
if (actualRemote !== upstream && actualRemote !== 'https://github.com/kaitk/goose-tls.git') {
  throw new Error(`Unexpected upstream remote: ${actualRemote}`);
}
if (git('rev-parse', 'v0.0.6^{commit}') !== sourceCommit) {
  throw new Error('The v0.0.6 source commit does not match the reviewed pin.');
}
if (git('cat-file', '-t', `${licenseCommit}:LICENSE-MIT`) !== 'blob'
    || git('cat-file', '-t', `${licenseCommit}:LICENSE-APACHE`) !== 'blob') {
  throw new Error('The reviewed upstream license files are unavailable.');
}
for (const file of [...upstreamFiles, ...licenseFiles]) {
  const commit = licenseFiles.includes(file) ? licenseCommit : sourceCommit;
  git('cat-file', '-e', `${commit}:${file}`);
}

console.log(`Source: ${source}`);
console.log(`Upstream: ${upstream}`);
console.log(`Code pin: ${sourceCommit} (v0.0.6)`);
console.log(`License pin: ${licenseCommit}`);
console.log(`Destination: ${target}`);
console.log(`Files: ${[...upstreamFiles, ...licenseFiles].length} upstream files`);
if (operation === 'plan') {
  if (fs.existsSync(target)) throw new Error(`Destination already exists: ${target}`);
  console.log('Plan only; no files written.');
  process.exit(0);
}

if (operation === 'verify') {
  if (!fs.statSync(target, { throwIfNoEntry: false })?.isDirectory()) {
    throw new Error(`Vendored module is missing: ${target}`);
  }
  const localChanges = new Set(['shim/tls.c', 'tls.goose']);
  for (const file of upstreamFiles) {
    const actual = fs.readFileSync(path.join(target, file));
    const expectedCommit = `${sourceCommit}:${file}`;
    if (!localChanges.has(file)) {
      const expected = execFileSync('git', ['-C', source, 'show', expectedCommit]);
      if (!actual.equals(expected)) throw new Error(`Vendored upstream file differs from its pin: ${file}`);
    }
  }
  for (const file of licenseFiles) {
    const actual = fs.readFileSync(path.join(target, file));
    const expected = execFileSync('git', ['-C', source, 'show', `${licenseCommit}:${file}`]);
    if (!actual.equals(expected)) throw new Error(`Vendored license differs from upstream: ${file}`);
  }
  const upstreamGoose = execFileSync('git', ['-C', source, 'show', `${sourceCommit}:tls.goose`], { encoding: 'utf8' });
  const expectedGoose = replaceOnce(
    upstreamGoose,
    '// offers, in its order of preference. TLS 1.3 only, with the same suites as\n// a server. False when a protocol name is empty or longer than 255 bytes.',
    '// offers, in its order of preference. TLS 1.2 and 1.3 only, with forward\n// secrecy and AEAD cipher suites. False when a protocol name is empty or\n// longer than 255 bytes.',
    'TLS client protocol documentation',
  );
  if (fs.readFileSync(path.join(target, 'tls.goose'), 'utf8') !== expectedGoose) {
    throw new Error('Vendored Goose API differs from the pinned source beyond the TLS 1.2 documentation change.');
  }
  const upstreamC = execFileSync('git', ['-C', source, 'show', `${sourceCommit}:shim/tls.c`], { encoding: 'utf8' });
  const clientProtocolSetup = `/* A client accepts TLS 1.2 and 1.3, retaining forward secrecy and AEAD-only
   cipher suites for TLS 1.2 while leaving TLS 1.3's suites explicit. */
static int tls_client_12_and_13(SSL_CTX *ctx) {
    if (SSL_CTX_set_min_proto_version(ctx, TLS1_2_VERSION) != 1 ||
        SSL_CTX_set_cipher_list(ctx, "ECDHE+AESGCM:ECDHE+CHACHA20") != 1 ||
        SSL_CTX_set_ciphersuites(ctx, "TLS_AES_128_GCM_SHA256:TLS_AES_256_GCM_SHA384:"
                                      "TLS_CHACHA20_POLY1305_SHA256") != 1)
        return 0;
    SSL_CTX_set_options(ctx, SSL_OP_NO_COMPRESSION);
    SSL_CTX_set_mode(ctx, SSL_MODE_RELEASE_BUFFERS);
    return 1;
}`;
  let expectedC = replaceOnce(
    upstreamC,
    '/* TLS 1.3 only, with its three AEAD suites in this order, for a server and a\n   client alike. */',
    '/* TLS 1.3 only, with its three AEAD suites in this order, for server contexts. */',
    'server protocol documentation',
  );
  expectedC = replaceOnce(
    expectedC,
    '\n/* A server context: TLS 1.3 only, its three AEAD suites,',
    `\n${clientProtocolSetup}\n\n/* A server context: TLS 1.3 only, its three AEAD suites,`,
    'TLS 1.2 client setup insertion point',
  );
  expectedC = replaceOnce(
    expectedC,
    '/* A client context: TLS 1.3 only, verifying the server\'s chain against the',
    '/* A client context: TLS 1.2 or TLS 1.3, verifying the server\'s chain against the',
    'client protocol documentation',
  );
  expectedC = replaceOnce(expectedC, 'if (!tls13_only(ctx)) goto fail;', 'if (!tls_client_12_and_13(ctx)) goto fail;', 'TLS 1.2 client call');
  if (fs.readFileSync(path.join(target, 'shim/tls.c'), 'utf8') !== expectedC) {
    throw new Error('Vendored C shim differs from the pinned source beyond the reviewed TLS 1.2 client change.');
  }
  console.log('Vendored upstream files and license notices match their reviewed pins.');
  console.log('Local TLS 1.2 client change is present.');
  process.exit(0);
}

if (fs.existsSync(target)) throw new Error(`Destination already exists: ${target}`);
const staged = fs.mkdtempSync(path.join(path.dirname(target), '.PgPoolTLS-stage-'));
try {
  for (const file of upstreamFiles) {
    const bytes = execFileSync('git', ['-C', source, 'show', `${sourceCommit}:${file}`]);
    const destination = path.join(staged, file);
    fs.mkdirSync(path.dirname(destination), { recursive: true });
    fs.writeFileSync(destination, bytes, { mode: 0o644 });
  }
  for (const file of licenseFiles) {
    const bytes = execFileSync('git', ['-C', source, 'show', `${licenseCommit}:${file}`]);
    fs.writeFileSync(path.join(staged, file), bytes, { mode: 0o644 });
  }
  fs.renameSync(staged, target);
} catch (error) {
  fs.rmSync(staged, { recursive: true, force: true });
  throw error;
}
console.log(`Copied reviewed source to ${target}`);
