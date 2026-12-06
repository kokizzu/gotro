import { spawn, spawnSync } from 'node:child_process';
import { accessSync, constants, readdirSync } from 'node:fs';
import net from 'node:net';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const operation = process.argv[2];
const moduleDirectories = ['A', 'B', 'C', 'D', 'F', 'I', 'L', 'M', 'S', 'T', 'W2', 'X', 'Z'];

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

function gooseFiles(directory) {
  const found = [];
  for (const entry of readdirSync(directory, { withFileTypes: true })) {
    const full = path.join(directory, entry.name);
    if (entry.isDirectory() && !entry.name.startsWith('.')) {
      found.push(...gooseFiles(full));
    } else if (entry.isFile() && entry.name.endsWith('.goose')) {
      found.push(path.relative(root, full));
    }
  }
  return found.sort();
}

function portFiles() {
  const found = ['smoke_test.goose'];
  for (const directory of moduleDirectories) {
    found.push(...gooseFiles(path.join(root, directory)));
  }
  return found.sort();
}

async function runTarantoolIntegration() {
  let attempts = 0;
  const sockets = new Set();
  const greeting = Buffer.alloc(128, 0x20);
  const response = Buffer.from([0xCE, 0, 0, 0, 10, 0x82, 0x00, 0x00, 0x01, 0xCE, 0, 0, 0, 1, 0x80]);
  const server = net.createServer((socket) => {
    const attempt = attempts++;
    sockets.add(socket);
    socket.once('close', () => sockets.delete(socket));
    if (attempt === 2 || attempt === 3) {
      socket.destroy();
      return;
    }
    socket.write(greeting);
    socket.once('data', () => {
      if (attempt === 0) socket.destroy();
      else if (attempt === 1 || attempt === 4) socket.end(response);
      else socket.destroy();
    });
  });
  await new Promise((resolve, reject) => {
    server.once('error', reject);
    server.listen(0, '127.0.0.1', resolve);
  });
  const port = server.address().port;
  const file = 'D/Tt/Tarantool_reconnect.integration.goose';
  console.log(`Goose integration run: ${file}`);
  let status = 1;
  try {
    const child = spawn(goose, ['run', file], {
      cwd: root,
      env: { ...process.env, GOTRO_TARANTOOL_TEST_PORT: String(port) },
      stdio: 'inherit',
    });
    status = await new Promise((resolve, reject) => {
      child.once('error', reject);
      child.once('close', (code) => resolve(code ?? 1));
    });
  } finally {
    for (const socket of sockets) socket.destroy();
    await new Promise((resolve) => server.close(resolve));
  }
  if (status !== 0 || attempts !== 5) {
    if (status === 0) console.error(`Expected 5 Tarantool connections, got ${attempts}`);
    process.exitCode = status || 1;
  }
}

async function runClickHouseIntegration() {
  let queryCount = 0;
  const sockets = new Set();
  const serverHello = Buffer.from([
    0, 21, ...Buffer.from('clickhouse-goose-test'),
    24, 8, 0xBC, 0xA9, 3,
    3, ...Buffer.from('UTC'),
    4, ...Buffer.from('test'),
    1,
  ]);
  const varUInt = (value) => {
    const output = [];
    let remaining = BigInt(value);
    while (remaining >= 0x80n) {
      output.push(Number((remaining & 0x7Fn) | 0x80n));
      remaining >>= 7n;
    }
    output.push(Number(remaining));
    return output;
  };
  const chString = (value) => [...varUInt(Buffer.byteLength(value)), ...Buffer.from(value)];
  const int32LE = (value) => { const bytes = Buffer.alloc(4); bytes.writeInt32LE(value); return [...bytes]; };
  const int64LE = (value) => { const bytes = Buffer.alloc(8); bytes.writeBigInt64LE(BigInt(value)); return [...bytes]; };
  const uint64LE = (value) => { const bytes = Buffer.alloc(8); bytes.writeBigUInt64LE(BigInt(value)); return [...bytes]; };
  const float64LE = (value) => { const bytes = Buffer.alloc(8); bytes.writeDoubleLE(value); return [...bytes]; };
  const dataBlock = (ids, names, deltas, wide, active, rates) => [
    1, // Data packet
    1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0, // block info
    6, ids.length,
    ...chString('id'), ...chString('UInt64'), 0,
    ...ids.flatMap(uint64LE),
    ...chString('name'), ...chString('String'), 0,
    ...names.flatMap(chString),
    ...chString('delta'), ...chString('Int32'), 0,
    ...deltas.flatMap(int32LE),
    ...chString('wide'), ...chString('Int64'), 0,
    ...wide.flatMap(int64LE),
    ...chString('active'), ...chString('Bool'), 0,
    ...active,
    ...chString('rate'), ...chString('Float64'), 0,
    ...rates.flatMap(float64LE),
  ];
  const block = [
    ...dataBlock([42], ['a'], [-5], ['-5000000000'], [1], [1.5]),
    ...dataBlock([99], ['bc'], [123], ['5000000000'], [0], [-2.25]),
    5, // EndOfStream
  ];
  const emptyBlock = [1, 1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0, 0, 0, 5];
  const server = net.createServer((socket) => {
    sockets.add(socket);
    socket.once('close', () => sockets.delete(socket));
    let helloReceived = false;
    let pending = Buffer.alloc(0);
    socket.on('data', (chunk) => {
      if (!helloReceived) {
        helloReceived = true;
        socket.write(serverHello);
        return;
      }
      pending = Buffer.concat([pending, chunk]);
      if (pending[0] === 0) pending = pending.subarray(1); // client addendum
      if (pending[0] === 1) {
        queryCount++;
        pending = Buffer.alloc(0);
        if (queryCount === 1) socket.write(Buffer.from(block));
        else if (queryCount === 2) socket.end(Buffer.from(emptyBlock));
      }
    });
  });
  await new Promise((resolve, reject) => {
    server.once('error', reject);
    server.listen(0, '127.0.0.1', resolve);
  });
  const port = server.address().port;
  const file = 'D/Ch/Native/Native_integration.goose';
  console.log(`Goose integration run: ${file}`);
  let status = 1;
  try {
    const child = spawn(goose, ['run', file], {
      cwd: root,
      env: { ...process.env, GOTRO_CLICKHOUSE_TEST_PORT: String(port) },
      stdio: 'inherit',
    });
    status = await new Promise((resolve, reject) => {
      child.once('error', reject);
      child.once('close', (code) => resolve(code ?? 1));
    });
  } finally {
    for (const socket of sockets) socket.destroy();
    await new Promise((resolve) => server.close(resolve));
  }
  if (status !== 0 || queryCount !== 2) {
    if (status === 0) console.error(`Expected two ClickHouse queries, got ${queryCount}`);
    process.exitCode = status || 1;
  }
}

if (operation === 'version') {
  invoke(['version']);
} else if (operation === 'fetch') {
  for (const file of portFiles().filter((name) => name.endsWith('_test.goose'))) {
    invoke(['fetch', file]);
  }
} else if (operation === 'format-check' || operation === 'format') {
  const flag = operation === 'format-check' ? ['--check'] : [];
  for (const file of portFiles()) invoke(['format', ...flag, file]);
} else if (operation === 'check' || operation === 'test') {
  const files = portFiles().filter((file) => file.endsWith('_test.goose'));
  if (files.length === 0) throw new Error('No Goose *_test.goose programs found in the ported packages');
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
} else if (operation === 'test-integration') {
  await runTarantoolIntegration();
  if ((process.exitCode ?? 0) !== 0) process.exit(process.exitCode);
  await runClickHouseIntegration();
} else {
  throw new Error('Usage: make goose-version | goose-fetch | goose-check | goose-test | goose-test-integration | goose-format | goose-format-check');
}
