import { spawn, spawnSync } from 'node:child_process';
import { createHmac } from 'node:crypto';
import { lookup } from 'node:dns/promises';
import { accessSync, constants, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, symlinkSync, writeFileSync } from 'node:fs';
import httpServer from 'node:http';
import httpsServer from 'node:https';
import net from 'node:net';
import os from 'node:os';
import path from 'node:path';
import { gzipSync } from 'node:zlib';
import nodeTls from 'node:tls';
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
    const versionOutput = version.stdout.trim();
    if (version.status === 0 && /^goose\s+\S+\s+\(runtime\s+[^)]+\)$/i.test(versionOutput)) return candidate;
  }
  throw new Error(
    'Goose language compiler not found or failed its version check; set GOOSE_BIN or add the compiler to PATH',
  );
}

const goose = findGoose();

function invoke(args, env = process.env) {
  const result = spawnSync(goose, args, { cwd: root, env, stdio: 'inherit' });
  if (result.error) throw result.error;
  if (result.status !== 0) process.exit(result.status ?? 1);
}

function invokeChecked(args, env = process.env, label = `Goose ${args.join(' ')}`) {
  const result = spawnSync(goose, args, { cwd: root, env, stdio: 'inherit' });
  if (result.error) throw result.error;
  if (result.status !== 0) throw new Error(`${label} failed (${result.status})`);
}

function buildGooseProgram(file, prefix) {
  const directory = mkdtempSync(path.join(os.tmpdir(), prefix));
  const executable = path.join(directory, 'program');
  const env = { ...process.env };
  const liburingRuntime = [
    '/usr/lib/x86_64-linux-gnu/liburing.so.2',
    '/lib/x86_64-linux-gnu/liburing.so.2',
    '/usr/lib/aarch64-linux-gnu/liburing.so.2',
    '/lib/aarch64-linux-gnu/liburing.so.2',
  ].find((candidate) => existsSync(candidate));
  if (liburingRuntime) {
    symlinkSync(liburingRuntime, path.join(directory, 'liburing.so'));
    env.LIBRARY_PATH = [directory, env.LIBRARY_PATH].filter(Boolean).join(path.delimiter);
  }
  const built = spawnSync(goose, ['build', '-o', executable, file], {
    cwd: root,
    env,
    encoding: 'utf8',
  });
  if (built.error || built.status !== 0) {
    rmSync(directory, { recursive: true, force: true });
    if (built.error) throw built.error;
    throw new Error(`Goose build failed for ${file} (${built.status}): ${built.stderr || built.stdout}`);
  }
  return { directory, executable };
}

function invokeCompiled(file) {
  const { directory, executable } = buildGooseProgram(file, 'gotro-goose-test-');
  try {
    const result = spawnSync(executable, [], { cwd: root, stdio: 'inherit' });
    if (result.error) throw result.error;
    if (result.status !== 0) process.exit(result.status ?? 1);
  } finally {
    rmSync(directory, { recursive: true, force: true });
  }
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

function zoneinfoFixtureTzif() {
  const abbreviation = Buffer.from('GOT\0');
  const data = Buffer.alloc(44 + 6 + abbreviation.length);
  data.write('TZif', 0, 'ascii');
  data.writeUInt32BE(1, 36); // One local-time type.
  data.writeUInt32BE(abbreviation.length, 40);
  data.writeInt32BE(1234, 44); // A distinct east-of-UTC fixture offset.
  data[48] = 0; // Standard time.
  data[49] = 0; // First abbreviation.
  abbreviation.copy(data, 50);
  return data;
}

function zoneinfoFixtureCrc32(data) {
  let crc = 0xffffffff;
  for (const byte of data) {
    crc ^= byte;
    for (let bit = 0; bit < 8; bit += 1) {
      crc = (crc >>> 1) ^ ((crc & 1) ? 0xedb88320 : 0);
    }
  }
  return (crc ^ 0xffffffff) >>> 0;
}

function zoneinfoFixtureZip(entryName, data) {
  const name = Buffer.from(entryName);
  const crc = zoneinfoFixtureCrc32(data);
  const local = Buffer.alloc(30 + name.length + data.length);
  local.writeUInt32LE(0x04034b50, 0);
  local.writeUInt16LE(20, 4);
  local.writeUInt32LE(crc, 14);
  local.writeUInt32LE(data.length, 18);
  local.writeUInt32LE(data.length, 22);
  local.writeUInt16LE(name.length, 26);
  name.copy(local, 30);
  data.copy(local, 30 + name.length);

  const central = Buffer.alloc(46 + name.length);
  central.writeUInt32LE(0x02014b50, 0);
  central.writeUInt16LE(20, 4);
  central.writeUInt16LE(20, 6);
  central.writeUInt32LE(crc, 16);
  central.writeUInt32LE(data.length, 20);
  central.writeUInt32LE(data.length, 24);
  central.writeUInt16LE(name.length, 28);
  name.copy(central, 46);

  const end = Buffer.alloc(22);
  end.writeUInt32LE(0x06054b50, 0);
  end.writeUInt16LE(1, 8);
  end.writeUInt16LE(1, 10);
  end.writeUInt32LE(central.length, 12);
  end.writeUInt32LE(local.length, 16);
  return Buffer.concat([local, central, end]);
}

function runZoneinfoParity() {
  const directory = mkdtempSync(path.join(os.tmpdir(), 'gotro-zoneinfo-parity-'));
  try {
    const entryName = 'Gotro/ZoneinfoOverride';
    const tzif = zoneinfoFixtureTzif();
    const directoryRoot = path.join(directory, 'directory');
    const zonePath = path.join(directoryRoot, ...entryName.split('/'));
    mkdirSync(path.dirname(zonePath), { recursive: true });
    writeFileSync(zonePath, tzif);
    const zipPath = path.join(directory, 'zoneinfo.zip');
    writeFileSync(zipPath, zoneinfoFixtureZip(entryName, tzif));

    invokeChecked(['check', 'T/Time_test.goose']);
    for (const source of [directoryRoot, zipPath]) {
      const env = {
        ...process.env,
        GOTRO_TIME_ZONEINFO_PARITY: '1',
        ZONEINFO: source,
      };
      console.log(`Go time.LoadLocation ZONEINFO fixture: ${source.endsWith('.zip') ? 'zip' : 'directory'}`);
      const goTest = spawnSync('go', ['test', '-count=1', './T', '-run', '^TestLoadLocationZoneinfoOverrideFixture$'], {
        cwd: root,
        env,
        stdio: 'inherit',
      });
      if (goTest.error) throw goTest.error;
      if (goTest.status !== 0) throw new Error(`Go ZONEINFO fixture failed (${goTest.status})`);
      invokeChecked(['run', 'T/Time_test.goose'], env, 'Goose ZONEINFO fixture');
    }
    console.log('Go/Goose T ZONEINFO directory and zip fixtures: ok');
  } finally {
    rmSync(directory, { recursive: true, force: true });
    if (existsSync(directory)) throw new Error(`ZONEINFO fixture scratch remains: ${directory}`);
    console.log(`Removed exact ZONEINFO fixture scratch: ${directory}`);
  }
}

function runLocalTZParity() {
  const directory = mkdtempSync(path.join(os.tmpdir(), 'gotro-local-tz-parity-'));
  try {
    const tzif = zoneinfoFixtureTzif();
    const zoneinfoRoot = path.join(directory, 'zoneinfo');
    const fakeZones = ['America/New_York', 'Gotro/UnknownLocalTZ'];
    for (const name of fakeZones) {
      const zonePath = path.join(zoneinfoRoot, ...name.split('/'));
      mkdirSync(path.dirname(zonePath), { recursive: true });
      writeFileSync(zonePath, tzif);
    }
    const customZonePath = path.join(directory, 'custom.tzif');
    writeFileSync(customZonePath, tzif);

    invokeChecked(['check', 'T/Time_test.goose']);
    const cases = [
      { label: 'TZ unset uses /etc/localtime', name: 'Local', kind: 'unset' },
      { label: 'empty TZ selects UTC', tz: '', name: 'UTC', kind: 'utc' },
      { label: 'colon-only TZ selects UTC', tz: ':', name: 'UTC', kind: 'utc' },
      { label: 'UTC TZ selects UTC', tz: 'UTC', name: 'UTC', kind: 'utc' },
      { label: 'named TZ ignores ZONEINFO override', tz: 'America/New_York', name: 'America/New_York', kind: 'new-york' },
      { label: 'colon-prefixed named TZ ignores ZONEINFO override', tz: ':America/New_York', name: 'America/New_York', kind: 'new-york' },
      { label: 'file-backed numeric TZ name retains TZif rules', tz: 'EST5EDT', name: 'EST5EDT', kind: 'new-york' },
      { label: 'absolute /etc/localtime keeps Local name', tz: '/etc/localtime', name: 'Local', kind: 'unset' },
      { label: 'absolute TZif path', tz: customZonePath, name: customZonePath, kind: 'custom' },
      { label: 'colon-prefixed absolute TZif path', tz: `:${customZonePath}`, name: customZonePath, kind: 'custom' },
      { label: 'unreadable absolute TZif path falls back to UTC', tz: path.join(directory, 'missing.tzif'), name: 'UTC', kind: 'utc' },
      { label: 'missing named TZ falls back to UTC', tz: 'Gotro/UnknownLocalTZ', name: 'UTC', kind: 'utc' },
      { label: 'POSIX TZ text falls back to UTC in Go', tz: 'AAA5BBB,M3.2.0/2,M11.1.0/2', name: 'UTC', kind: 'utc' },
    ];
    for (const testCase of cases) {
      const env = {
        ...process.env,
        GOTRO_TIME_LOCAL_TZ_PARITY: '1',
        GOTRO_TIME_LOCAL_TZ_CASE: testCase.kind,
        GOTRO_TIME_LOCAL_TZ_EXPECTED_NAME: testCase.name,
        ZONEINFO: zoneinfoRoot,
      };
      if (testCase.tz === undefined) delete env.TZ;
      else env.TZ = testCase.tz;
      console.log(`Go time.LoadLocation Local fixture: ${testCase.label}`);
      const goTest = spawnSync('go', ['test', '-count=1', './T', '-run', '^TestLoadLocationLocalTZFixture$'], {
        cwd: root,
        env,
        stdio: 'inherit',
      });
      if (goTest.error) throw goTest.error;
      if (goTest.status !== 0) throw new Error(`Go local TZ fixture failed (${goTest.status})`);
      invokeChecked(['run', 'T/Time_test.goose'], env, 'Goose local TZ fixture');
    }
    console.log('Go/Goose T.LoadLocation Local TZ fixtures: ok');
  } finally {
    rmSync(directory, { recursive: true, force: true });
    if (existsSync(directory)) throw new Error(`local TZ fixture scratch remains: ${directory}`);
    console.log(`Removed exact local TZ fixture scratch: ${directory}`);
  }
}

async function runTarantoolIntegration() {
  let attempts = 0;
  let pingCount = 0;
  let sqlCount = 0;
  let dmlCount = 0;
  let closedConnectionErrorSent = false;
  const sockets = new Set();
  const greeting = Buffer.alloc(128, 0x20);
  const sqlResponseBody = Buffer.from([0x81, 0x30, 0x91, 0x92, 0x2A, 0xA2, 0x6F, 0x6B]);
  const sqlRequestBodies = [
    Buffer.from([0x82, 0x40, 0xAC, ...Buffer.from('SELECT retry'), 0x41, 0x90]),
    Buffer.from([0x82, 0x40, 0xA8, ...Buffer.from('SELECT ?'), 0x41, 0x91, 0x07]),
    Buffer.from([0x82, 0x40, 0xAA, ...Buffer.from('SELECT :id'), 0x41, 0x91, 0x81, 0xA2, 0x69, 0x64, 0x07]),
    Buffer.concat([
      Buffer.from([0x82, 0x40, 0xAF]),
      Buffer.from('SELECT :profile'),
      Buffer.from([0x41]),
      Buffer.from('9181a770726f66696c6584a56974656d7393a178c40100d6ff00000001b174696d657374616d705f7365636f6e6473c70cff00000000ffffffffffffffffb474696d657374616d705f6672616374696f6e616cd7ff0000000400000001a9657874656e73696f6ed405aa', 'hex'),
    ]),
  ];
  const pipelineRequestBodies = [
    Buffer.from([0x82, 0x40, 0xB1, ...Buffer.from('SELECT pipeline 1'), 0x41, 0x90]),
    Buffer.from([0x82, 0x40, 0xB1, ...Buffer.from('SELECT pipeline 2'), 0x41, 0x90]),
    Buffer.from([0x82, 0x40, 0xB1, ...Buffer.from('SELECT pipeline 3'), 0x41, 0x90]),
  ];
  const retryLimitBody = Buffer.concat([
    Buffer.from([0x82, 0x40, 0xB2]), Buffer.from('SELECT retry limit'), Buffer.from([0x41, 0x90]),
  ]);
  const extraRetryBody = Buffer.concat([
    Buffer.from([0x82, 0x40, 0xB2]), Buffer.from('SELECT retry extra'), Buffer.from([0x41, 0x90]),
  ]);
  let retryLimitRequests = 0;
  let extraRetryRequests = 0;
  let pipelineCount = 0;
  const pipelinePending = [];
  const dmlRequests = [
    [0x01, [0x86, 0x14, 0x00, 0x13, 0x00, 0x12, 0x0A, 0x10, 0x10, 0x11, 0x00, 0x20, 0x91, 0x01]],
    [0x02, [0x82, 0x10, 0x10, 0x21, 0x91, 0x2A]],
    [0x03, [0x82, 0x10, 0x10, 0x21, 0x91, 0x2A]],
    [0x05, [0x83, 0x10, 0x10, 0x11, 0x00, 0x20, 0x91, 0x01]],
    [0x04, [0x84, 0x10, 0x10, 0x11, 0x00, 0x20, 0x91, 0x01, 0x21, 0x90]],
    [0x09, [0x83, 0x10, 0x10, 0x21, 0x91, 0x2A, 0x28, 0x90]],
  ].map(([type, body]) => [type, Buffer.from(body)]);
  const responseFrame = (sync, body, status = 0) => {
    const syncBytes = Buffer.alloc(4);
    syncBytes.writeUInt32BE(sync);
    const statusBytes = status <= 0x7f
      ? Buffer.from([status])
      : Buffer.from([0xcd, (status >> 8) & 0xff, status & 0xff]);
    const payload = Buffer.concat([Buffer.from([0x82, 0x00]), statusBytes, Buffer.from([0x01, 0xCE]), syncBytes, body]);
    const prefix = Buffer.alloc(5);
    prefix[0] = 0xCE;
    prefix.writeUInt32BE(payload.length, 1);
    return Buffer.concat([prefix, payload]);
  };
  const server = net.createServer((socket) => {
    const attempt = attempts++;
    sockets.add(socket);
    socket.once('close', () => sockets.delete(socket));
    if (attempt === 4) {
      socket.destroy();
      return;
    }
    socket.write(greeting);
    let pending = Buffer.alloc(0);
    socket.on('data', (chunk) => {
      pending = Buffer.concat([pending, chunk]);
      while (pending.length >= 5) {
        if (pending[0] !== 0xCE) {
          socket.destroy();
          return;
        }
        const length = pending.readUInt32BE(1);
        if (length < 9 || length > 67108864) {
          socket.destroy();
          return;
        }
        if (pending.length < 5 + length) return;
        const payload = pending.subarray(5, 5 + length);
        pending = pending.subarray(5 + length);
        if (payload[0] !== 0x82 || payload[1] !== 0x00 || payload[3] !== 0x01 || payload[4] !== 0xCE) {
          socket.destroy();
          return;
        }
        const requestType = payload[2];
        const sync = payload.readUInt32BE(5);
        if (requestType === 0x40) pingCount++;
        if (attempt === 0) {
          socket.destroy();
          return;
        }
        if (requestType === 0x40) {
          socket.write(responseFrame(sync, Buffer.from([0x80])));
          continue;
        }
        if (requestType === 0x0B) {
          const body = payload.subarray(9);
          if (body.equals(retryLimitBody)) {
            retryLimitRequests++;
            socket.write(responseFrame(sync, Buffer.from([0x80]), 0x4001));
            continue;
          }
          if (body.equals(extraRetryBody)) {
            extraRetryRequests++;
            if (extraRetryRequests <= 3) {
              socket.write(responseFrame(sync, Buffer.from([0x80]), 0x4001));
            } else {
              socket.write(responseFrame(sync, sqlResponseBody));
            }
            continue;
          }
          if (pipelineCount < pipelineRequestBodies.length && body.equals(pipelineRequestBodies[pipelineCount])) {
            pipelinePending.push({ sync, index: pipelineCount });
            pipelineCount++;
            if (pipelinePending.length === pipelineRequestBodies.length) {
              for (const request of [...pipelinePending].reverse()) {
                const bodyValue = Buffer.from([0x81, 0x30, 0x91, request.index + 1]);
                const status = request.index === 1 ? 32770 : request.index === 0 ? 16385 : 0;
                socket.write(responseFrame(request.sync, bodyValue, status));
              }
              pipelinePending.length = 0;
            }
            continue;
          }
          if (sqlCount >= sqlRequestBodies.length || !body.equals(sqlRequestBodies[sqlCount])) {
            socket.destroy();
            return;
          }
          if (sqlCount === 0 && !closedConnectionErrorSent) {
            closedConnectionErrorSent = true;
            socket.write(responseFrame(sync, Buffer.from([0x80]), 0x4001));
            continue;
          }
          sqlCount++;
          socket.write(responseFrame(sync, sqlResponseBody));
          continue;
        }
        if (dmlCount < dmlRequests.length) {
          const [expectedType, expectedBody] = dmlRequests[dmlCount];
          const body = payload.subarray(9);
          if (requestType !== expectedType || !body.equals(expectedBody)) {
            socket.destroy();
            return;
          }
          dmlCount++;
          const responseSync = dmlCount === dmlRequests.length ? sync + 1 : sync;
          socket.write(responseFrame(responseSync, Buffer.from([0x80])));
          continue;
        }
        socket.destroy();
        return;
      }
    });
  });
  await new Promise((resolve, reject) => {
    server.once('error', reject);
    server.listen(0, '127.0.0.1', resolve);
  });
  const port = server.address().port;
  const file = 'D/Tt/Tarantool_reconnect.integration.goose';
  console.log(`Goose integration run: ${file}`);
  const { directory, executable } = buildGooseProgram(file, 'gotro-tarantool-reconnect-');
  let status = 1;
  try {
    const child = spawn(executable, [], {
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
    rmSync(directory, { recursive: true, force: true });
  }
  if (status !== 0 || attempts !== 11 || pingCount !== 3 || sqlCount !== sqlRequestBodies.length || pipelineCount !== pipelineRequestBodies.length || dmlCount !== dmlRequests.length || retryLimitRequests !== 2 || extraRetryRequests !== 4 || !closedConnectionErrorSent) {
    if (status === 0) console.error(`Expected 11 Tarantool connections, 3 pings, ${sqlRequestBodies.length} bound SQL queries, ${pipelineRequestBodies.length} pipelined queries, ${dmlRequests.length} CRUD requests, 2 limited retry requests, and 4 extended retry requests; got ${attempts}, ${pingCount}, ${sqlCount}, ${pipelineCount}, ${dmlCount}, ${retryLimitRequests}, and ${extraRetryRequests}`);
    process.exitCode = status || 1;
  }
}

async function runTarantoolPoolIntegration() {
  let connectionCount = 0;
  let requestCount = 0;
  let authCount = 0;
  let serverError = null;
  const sockets = new Set();
  const greeting = Buffer.alloc(128, 0x20);
  Buffer.from(Buffer.from('01234567890123456789012345678901').toString('base64')).copy(greeting, 64);
  const responseFrame = (sync, body) => {
    const syncBytes = Buffer.alloc(4);
    syncBytes.writeUInt32BE(sync);
    const payload = Buffer.concat([Buffer.from([0x82, 0x00, 0x00, 0x01, 0xCE]), syncBytes, body]);
    const prefix = Buffer.alloc(5);
    prefix[0] = 0xCE;
    prefix.writeUInt32BE(payload.length, 1);
    return Buffer.concat([prefix, payload]);
  };
  const server = net.createServer((socket) => {
    connectionCount++;
    sockets.add(socket);
    socket.once('close', () => sockets.delete(socket));
    socket.on('error', () => {});
    socket.write(greeting);
    let pending = Buffer.alloc(0);
    let expectedSync = 1;
    socket.on('data', (chunk) => {
      pending = Buffer.concat([pending, chunk]);
      while (pending.length >= 5) {
        if (pending[0] !== 0xCE) {
          serverError ??= new Error('Tarantool pool peer received an invalid frame marker');
          socket.destroy();
          return;
        }
        const length = pending.readUInt32BE(1);
        if (length < 9 || length > 67108864) {
          serverError ??= new Error('Tarantool pool peer received an invalid frame length');
          socket.destroy();
          return;
        }
        if (pending.length < length + 5) return;
        const payload = pending.subarray(5, length + 5);
        pending = pending.subarray(length + 5);
        if (payload[0] !== 0x82 || payload[1] !== 0x00 || payload[3] !== 0x01 || payload[4] !== 0xCE) {
          serverError ??= new Error('Tarantool pool peer received an unexpected request');
          socket.destroy();
          return;
        }
        const sync = payload.readUInt32BE(5);
        if (payload[2] === 7) {
          const authPrefix = Buffer.concat([
            Buffer.from([0x82, 0x23, 0xA9]), Buffer.from('pool-user'),
            Buffer.from([0x21, 0x92, 0xA9]), Buffer.from('chap-sha1'),
            Buffer.from([0xC4, 0x14]),
          ]);
          const authBody = payload.subarray(9);
          if (sync !== 1 || authBody.length !== authPrefix.length + 20
            || !authBody.subarray(0, authPrefix.length).equals(authPrefix)) {
            serverError ??= new Error('Tarantool pool peer received invalid CHAP-SHA1 auth');
            socket.destroy();
            return;
          }
          authCount++;
          expectedSync = 2;
          socket.write(responseFrame(sync, Buffer.from([0x80])));
          continue;
        }
        if (payload[2] !== 0x40 || sync !== expectedSync++
          || !payload.subarray(9).equals(Buffer.from([0x80]))) {
          serverError ??= new Error('Tarantool pool peer received an invalid ping or sync ID');
          socket.destroy();
          return;
        }
        const index = requestCount++;
        if (index === 6) {
          socket.destroy();
          continue;
        }
        const delay = index === 5 ? 350 : index < 4 ? 120 : 0;
        setTimeout(() => {
          if (!socket.destroyed) socket.write(responseFrame(sync + (index === 4 ? 1 : 0), Buffer.from([0x80])));
        }, delay);
      }
    });
  });
  await new Promise((resolve, reject) => {
    server.once('error', reject);
    server.listen(0, '127.0.0.1', resolve);
  });
  const databasePort = server.address().port;
  let databaseHost = 'localhost.localdomain';
  try {
    await lookup(databaseHost, { family: 4 });
  } catch {
    databaseHost = 'localhost';
  }
  let freeHttpPort;
  const file = 'D/Tt/Tarantool_pool.integration.goose';
  console.log(`Goose integration run: ${file}`);
  let directory = null;
  let executable = null;
  let child = null;
  let closeChild;
  const childClosed = new Promise((resolve) => { closeChild = resolve; });
  const response = (pathname) => new Promise((resolve, reject) => {
    const req = httpServer.request({ hostname: '127.0.0.1', port: freeHttpPort, path: pathname, method: 'GET' }, (res) => {
      const chunks = [];
      res.on('data', (chunk) => chunks.push(chunk));
      res.on('end', () => resolve({ status: res.statusCode, body: Buffer.concat(chunks).toString('utf8') }));
    });
    req.once('error', reject);
    req.end();
  });
  try {
    freeHttpPort = await new Promise((resolve, reject) => {
      const reservation = net.createServer();
      reservation.once('error', reject);
      reservation.listen(0, '127.0.0.1', () => {
        const port = reservation.address().port;
        reservation.close((error) => error ? reject(error) : resolve(port));
      });
    });
    ({ directory, executable } = buildGooseProgram(file, 'gotro-tarantool-pool-'));
    child = spawn(executable, [], {
      cwd: root,
      env: {
        ...process.env,
        GOTRO_TARANTOOL_POOL_DB_HOST: databaseHost,
        GOTRO_TARANTOOL_POOL_DB_PORT: String(databasePort),
        GOTRO_TARANTOOL_POOL_HTTP_PORT: String(freeHttpPort),
      },
      stdio: 'inherit',
    });
    child.once('error', (error) => { serverError ??= error; closeChild(1); });
    child.once('close', (code) => closeChild(code ?? 1));
    const deadline = Date.now() + 10000;
    let ready = false;
    while (!ready && Date.now() < deadline) {
      try {
        const health = await response('/health');
        ready = health.status === 200 && health.body === 'ready';
      } catch {
        await new Promise((resolve) => setTimeout(resolve, 50));
      }
    }
    if (!ready) throw new Error('Tarantool pool HTTP test server did not become ready');

    const first = await Promise.all([
      response('/ping'), response('/ping'), response('/ping'), response('/ping'), response('/ping'),
    ]);
    if (first.filter((result) => result.status === 200 && result.body === 'ok').length !== 4
      || first.filter((result) => result.status === 503).length !== 1) {
      throw new Error(`Tarantool pool concurrent requests failed: ${JSON.stringify(first)}`);
    }
    const badSync = await response('/bad-sync');
    if (badSync.status !== 502) throw new Error(`Tarantool pool sync mismatch returned ${badSync.status}, expected 502`);
    const timedOut = await response('/timeout');
    if (timedOut.status !== 504) throw new Error(`Tarantool pool timeout returned ${timedOut.status}, expected 504`);
    const disconnected = await response('/disconnect');
    if (disconnected.status !== 502) throw new Error(`Tarantool pool transport drop returned ${disconnected.status}, expected 502`);
    const recovered = await Promise.all([response('/ping'), response('/ping')]);
    if (recovered.some((result) => result.status !== 200 || result.body !== 'ok')) {
      throw new Error(`Tarantool pool did not recover and replace its timed-out connection: ${JSON.stringify(recovered)}`);
    }
    const value = await response('/value');
    if (value.status !== 200 || value.body !== 'ok') {
      throw new Error(`Tarantool pool did not retain its response body: ${JSON.stringify(value)}`);
    }
    if (requestCount !== 10 || authCount !== 5 || connectionCount !== 5 || serverError !== null) {
      throw new Error(`Tarantool pool expected ten pings, five auth exchanges, and five connections; got ${requestCount} pings, ${authCount} auth exchanges, and ${connectionCount} connections${serverError ? ` (${serverError.message})` : ''}`);
    }

    child.kill('SIGTERM');
    const exitStatus = await Promise.race([
      childClosed,
      new Promise((resolve) => setTimeout(() => resolve(1), 5000)),
    ]);
    if (exitStatus !== 0) throw new Error(`Tarantool pool server exited with status ${exitStatus}`);
  } finally {
    if (child && child.exitCode === null && child.signalCode === null) {
      child.kill('SIGTERM');
      await Promise.race([childClosed, new Promise((resolve) => setTimeout(resolve, 2000))]);
    }
    for (const socket of sockets) socket.destroy();
    await new Promise((resolve) => server.close(resolve));
    if (directory) rmSync(directory, { recursive: true, force: true });
  }
}

async function runTarantoolMigrationIntegration() {
  const packUInt = (value) => Buffer.from([value]);
  const packUIntValue = (value) => {
    if (value <= 0x7f) return Buffer.from([value]);
    if (value <= 0xff) return Buffer.from([0xcc, value]);
    if (value <= 0xffff) return Buffer.from([0xcd, value >> 8, value & 0xff]);
    if (value <= 0xffffffff) {
      const bytes = Buffer.alloc(5);
      bytes[0] = 0xce;
      bytes.writeUInt32BE(value, 1);
      return bytes;
    }
    throw new Error('Tarantool migration fixture integer exceeds uint32');
  };
  const packIntValue = (value) => {
    if (value < 0 && value >= -32) return Buffer.from([0x100 + value]);
    return packUIntValue(value);
  };
  const packString = (value) => {
    const bytes = Buffer.from(value);
    if (bytes.length <= 31) return Buffer.concat([Buffer.from([0xa0 | bytes.length]), bytes]);
    if (bytes.length <= 0xff) return Buffer.concat([Buffer.from([0xd9, bytes.length]), bytes]);
    if (bytes.length <= 0xffff) {
      return Buffer.concat([Buffer.from([0xda, bytes.length >> 8, bytes.length & 0xff]), bytes]);
    }
    throw new Error('Tarantool migration fixture string exceeds str16 length');
  };
  const packArray = (values) => Buffer.concat([Buffer.from([0x90 | values.length]), ...values]);
  const packMap = (entries) => Buffer.concat([Buffer.from([0x80 | entries.length]), ...entries.flat()]);
  const packBool = (value) => Buffer.from([value ? 0xc3 : 0xc2]);
  const packField = (name, type, nullable = false) => packMap([
    [packString('name'), packString(name)],
    [packString('type'), packString(type)],
    ...(nullable ? [[packString('is_nullable'), Buffer.from([0xc3])]] : []),
  ]);
  const callBody = (name, args) => packMap([
    [packUInt(0x22), packString(name)],
    [packUInt(0x21), args],
  ]);
  const indexArgs = (indexName, parts, unique, sequence = '', type = '') => packArray([
    packString(indexName),
    packMap([
      [packString('parts'), packArray(parts.map(packString))],
      [packString('if_not_exists'), packBool(true)],
      [packString('unique'), packBool(unique)],
      ...(sequence ? [[packString('sequence'), packString(sequence)]] : []),
      ...(type ? [[packString('type'), packString(type)]] : []),
    ]),
  ]);
  const alterIndexArgs = (parts, unique, sequence = '', type = '') => packArray([
    packMap([
      [packString('parts'), packArray(parts.map(packString))],
      [packString('unique'), packBool(unique)],
      ...(sequence ? [[packString('sequence'), packString(sequence)]] : []),
      ...(type ? [[packString('type'), packString(type)]] : []),
    ]),
  ]);
  const emptyArgs = Buffer.from([0x90]);
  const createArgs = (spaceName) => packArray([
    packString(spaceName),
    packMap([
      [packString('engine'), packString('vinyl')],
      [packString('if_not_exists'), Buffer.from([0xc3])],
    ]),
  ]);
  const createBody = callBody('box.schema.space.create', createArgs('songs'));
  const formatArgs = (nullableFrom) => packArray([
    packArray([
      packField('id', 'unsigned', 0 >= nullableFrom),
      packField('name', 'string', 1 >= nullableFrom),
      packField('age', 'integer', 2 >= nullableFrom),
    ]),
  ]);
  const changedFormatArgs = (nullableFrom) => packArray([
    packArray([
      packField('id', 'unsigned', 0 >= nullableFrom),
      packField('name', 'integer', 1 >= nullableFrom),
    ]),
  ]);
  const signedFormatArgs = (nullableFrom) => packArray([
    packArray([
      packField('id', 'integer', 0 >= nullableFrom),
      packField('value', 'string', 1 >= nullableFrom),
    ]),
  ]);
  const idChangedFormatArgs = (nullableFrom) => packArray([
    packArray([
      packField('id', 'unsigned', 0 >= nullableFrom),
      packField('value', 'string', 1 >= nullableFrom),
    ]),
  ]);
  const idRenamedFormatArgs = (nullableFrom) => packArray([
    packArray([
      packField('id', 'unsigned', 0 >= nullableFrom),
      packField('value', 'string', 1 >= nullableFrom),
    ]),
  ]);
  const oldFormat = packMap([[
    packUInt(0x30),
    packArray([packArray([packField('id', 'unsigned'), packField('name', 'string')])]),
  ]]);
  const emptyFormat = packMap([[
    packUInt(0x30), packArray([packArray([])]),
  ]]);
  const migratedFormat = packMap([[
    packUInt(0x30),
    packArray([packArray([
      packField('id', 'unsigned'),
      packField('name', 'string'),
      packField('age', 'integer'),
    ])]),
  ]]);
  const changedFormat = packMap([[
    packUInt(0x30), packArray([packArray([
      packField('id', 'unsigned'), packField('name', 'integer'),
    ])]),
  ]]);
  const signedOldFormat = packMap([[
    packUInt(0x30), packArray([packArray([
      packField('id', 'integer'), packField('value', 'integer'),
    ])]),
  ]]);
  const signedFormat = packMap([[
    packUInt(0x30), packArray([packArray([
      packField('id', 'integer'), packField('value', 'string'),
    ])]),
  ]]);
  const idChangedOldFormat = packMap([[
    packUInt(0x30), packArray([packArray([
      packField('id', 'string'), packField('value', 'integer'),
    ])]),
  ]]);
  const idChangedFormat = packMap([[
    packUInt(0x30), packArray([packArray([
      packField('id', 'unsigned'), packField('value', 'string'),
    ])]),
  ]]);
  const idRenamedOldFormat = packMap([[
    packUInt(0x30), packArray([packArray([
      packField('key', 'unsigned'), packField('value', 'integer'),
    ])]),
  ]]);
  const idRenamedFormat = packMap([[
    packUInt(0x30), packArray([packArray([
      packField('id', 'unsigned'), packField('value', 'string'),
    ])]),
  ]]);
  const emptyData = packMap([[packUInt(0x30), packArray([])]]);
  const largeUnsignedMaximum = 20160001;
  const largeSignedMaximum = 20159998;
  const boundsData = (minimum, maximum) => packMap([[
    packUInt(0x30), packArray([packArray([packIntValue(minimum), packIntValue(maximum)])]),
  ]]);
  const sqlBody = (query) => packMap([
    [packUInt(0x40), packString(query)],
    [packUInt(0x41), emptyArgs],
  ]);
  const backfillUpdates = (space, assignment, minimum, maximum) => {
    const updates = [];
    let start = minimum;
    while (true) {
      if (maximum - start < 20000) {
        updates.push([0x0b, sqlBody(`UPDATE "${space}" SET ${assignment} WHERE "id" >= ${start}`), emptyData]);
        break;
      }
      const end = start + 20000;
      if (end > maximum) {
        updates.push([0x0b, sqlBody(`UPDATE "${space}" SET ${assignment} WHERE "id" >= ${start}`), emptyData]);
        break;
      }
      updates.push([0x0b, sqlBody(`UPDATE "${space}" SET ${assignment} WHERE "id" >= ${start} AND "id" < ${end}`), emptyData]);
      start = end;
    }
    return updates;
  };
  const expected = [
    [0x0a, createBody, emptyData],
    [0x0a, callBody('box.space.songs:format', emptyArgs), oldFormat],
    [0x0a, callBody('box.space.songs:format', formatArgs(2)), emptyData],
    [0x0b, sqlBody('SELECT MIN("id"), MAX("id") FROM "songs"'), boundsData(1, largeUnsignedMaximum)],
    [0x0a, callBody('box.space.songs:format', formatArgs(3)), emptyData],
    [0x0a, callBody('box.schema.sequence.create', packArray([
      packString('songs_id'), packMap([[packString('if_not_exists'), packBool(true)]])])), emptyData],
    [0x0a, callBody('box.space.songs:create_index', indexArgs('id', ['id'], true, 'songs_id')), emptyData],
    [0x0a, callBody('box.space.songs:create_index', indexArgs('name', ['name'], true)), emptyData],
    [0x0a, callBody('box.space.songs:create_index', indexArgs('name__age', ['name', 'age'], true)), emptyData],
    [0x0a, callBody('box.space.songs:create_index', indexArgs('age', ['age'], false)), emptyData],
    [0x0a, callBody('box.schema.space.create', createArgs('fresh')), emptyData],
    [0x0a, callBody('box.space.fresh:format', emptyArgs), emptyFormat],
    [0x0a, callBody('box.space.fresh:format', formatArgs(3)), emptyData],
    [0x0a, callBody('box.schema.sequence.create', packArray([
      packString('fresh_id'), packMap([[packString('if_not_exists'), packBool(true)]])])), emptyData],
    [0x0a, callBody('box.space.fresh:create_index', indexArgs('id', ['id'], true, 'fresh_id')), emptyData],
    [0x0a, callBody('box.space.fresh:create_index', indexArgs('name', ['name'], true)), emptyData],
    [0x0a, callBody('box.space.fresh:create_index', indexArgs('name__age', ['name', 'age'], true)), emptyData],
    [0x0a, callBody('box.space.fresh:create_index', indexArgs('age', ['age'], false)), emptyData],
    [0x0a, callBody('box.schema.space.create', createArgs('changed')), emptyData],
    [0x0a, callBody('box.space.changed:format', emptyArgs), migratedFormat],
    [0x0a, callBody('box.space.changed:format', changedFormatArgs(1)), emptyData],
    [0x0b, sqlBody('SELECT MIN("id"), MAX("id") FROM "changed"'), boundsData(5, 5)],
    [0x0b, sqlBody('UPDATE "changed" SET "name" = 0 WHERE "id" >= 5'), emptyData],
    [0x0a, callBody('box.space.changed:format', changedFormatArgs(2)), emptyData],
    [0x0a, callBody('box.schema.space.create', createArgs('signed')), emptyData],
    [0x0a, callBody('box.space.signed:format', emptyArgs), signedOldFormat],
    [0x0a, callBody('box.space.signed:format', signedFormatArgs(1)), emptyData],
    [0x0b, sqlBody('SELECT MIN("id"), MAX("id") FROM "signed"'), boundsData(-2, largeSignedMaximum)],
    [0x0a, callBody('box.space.signed:format', signedFormatArgs(2)), emptyData],
    [0x0a, callBody('box.schema.space.create', createArgs('idchanged')), emptyData],
    [0x0a, callBody('box.space.idchanged:format', emptyArgs), idChangedOldFormat],
    [0x0a, callBody('box.space.idchanged:format', idChangedFormatArgs(0)), emptyData],
    [0x0b, sqlBody('UPDATE "idchanged" SET "id" = 0, "value" = \'\''), emptyData],
    [0x0a, callBody('box.space.idchanged:format', idChangedFormatArgs(2)), emptyData],
    [0x0a, callBody('box.schema.space.create', createArgs('idrenamed')), emptyData],
    [0x0a, callBody('box.space.idrenamed:format', emptyArgs), idRenamedOldFormat],
    [0x0a, callBody('box.space.idrenamed:format', idRenamedFormatArgs(1)), emptyData],
    [0x0b, sqlBody('UPDATE "idrenamed" SET "value" = \'\''), emptyData],
    [0x0a, callBody('box.space.idrenamed:format', idRenamedFormatArgs(2)), emptyData],
    [0x0a, callBody('box.space.songs:format', emptyArgs), migratedFormat],
    [0x0a, callBody('box.space.fresh:format', emptyArgs), migratedFormat],
    [0x0a, callBody('box.space.changed:format', emptyArgs), changedFormat],
    [0x0a, callBody('box.space.signed:format', emptyArgs), signedFormat],
    [0x0a, callBody('box.space.idchanged:format', emptyArgs), idChangedFormat],
    [0x0a, callBody('box.space.idrenamed:format', emptyArgs), idRenamedFormat],
    [0x0a, callBody('box.space.songs.index.age:alter', alterIndexArgs(['age'], true)), emptyData],
    [0x0a, callBody('box.space.songs.index.name__age:drop', emptyArgs), emptyData],
    [0x0a, callBody('box.space.songs.index.age:alter', alterIndexArgs(['age'], true)), emptyData],
    [0x0a, callBody('box.space.songs.index.name__age:drop', emptyArgs), emptyData],
    [0x0a, callBody('box.space.songs:format', emptyArgs), migratedFormat],
    [0x0a, callBody('box.space.songs:format', emptyArgs), migratedFormat],
    [0x0a, callBody('box.space.fresh:truncate', emptyArgs), emptyData],
    [0x0a, callBody('box.space.fresh:drop', emptyArgs), emptyData],
  ];
  const songsRangeStart = expected.findIndex(([, body]) =>
    body.equals(sqlBody('SELECT MIN("id"), MAX("id") FROM "songs"'))) + 1;
  const songsRanges = backfillUpdates('songs', '"age" = 0', 1, largeUnsignedMaximum);
  expected.splice(songsRangeStart, 0, ...songsRanges);
  const signedBoundsIndex = expected.findIndex(([, body]) =>
    body.equals(sqlBody('SELECT MIN("id"), MAX("id") FROM "signed"')));
  const signedRangeStart = signedBoundsIndex + 1;
  const signedRanges = backfillUpdates('signed', '"value" = \'\'', -2, largeSignedMaximum);
  expected.splice(signedRangeStart, 0, ...signedRanges);
  if (songsRanges.length <= 1008 || signedRanges.length <= 1008) {
    throw new Error('Tarantool migration fixture must exceed the bounded queue plus all worker slots');
  }
  const consumed = expected.map(() => false);
  const songsRangeIndexes = songsRanges.map((_, index) => songsRangeStart + index);
  const signedRangeIndexes = signedRanges.map((_, index) => signedRangeStart + index);
  // Only the two concurrent range groups may arrive out of order. Every
  // surrounding schema request must retain its original migration order.
  const parallelGroups = new Map([
    [songsRangeStart, songsRangeIndexes],
    [signedRangeStart, signedRangeIndexes],
  ]);
  let expectedIndex = 0;
  let attempts = 0;
  let requestCount = 0;
  let serverError = null;
  const sockets = new Set();
  const greeting = Buffer.alloc(128, 0x20);
  const responseFrame = (sync, body) => {
    const syncBytes = Buffer.alloc(4);
    syncBytes.writeUInt32BE(sync);
    const payload = Buffer.concat([Buffer.from([0x82, 0x00, 0x00, 0x01, 0xce]), syncBytes, body]);
    const prefix = Buffer.alloc(5);
    prefix[0] = 0xce;
    prefix.writeUInt32BE(payload.length, 1);
    return Buffer.concat([prefix, payload]);
  };
  const server = net.createServer((socket) => {
    attempts++;
    sockets.add(socket);
    let delayedFirstRangeUpdate = false;
    socket.once('close', () => sockets.delete(socket));
    socket.write(greeting);
    let pending = Buffer.alloc(0);
    socket.on('data', (chunk) => {
      pending = Buffer.concat([pending, chunk]);
      while (pending.length >= 5) {
        if (pending[0] !== 0xce) { socket.destroy(); return; }
        const length = pending.readUInt32BE(1);
        if (length < 9 || length > 67108864) { socket.destroy(); return; }
        if (pending.length < 5 + length) return;
        const payload = pending.subarray(5, 5 + length);
        pending = pending.subarray(5 + length);
        if (payload[0] !== 0x82 || payload[1] !== 0x00 || payload[3] !== 0x01 || payload[4] !== 0xce) {
          socket.destroy();
          return;
        }
        const sync = payload.readUInt32BE(5);
        const actual = [payload[2], payload.subarray(9)];
        const group = parallelGroups.get(expectedIndex);
        let matched = -1;
        if (group) {
          matched = group.find((index) =>
            !consumed[index] && actual[0] === expected[index][0] && actual[1].equals(expected[index][1])) ?? -1;
          if (matched >= 0 && group.every((index) => consumed[index] || index === matched)) {
            expectedIndex = group[group.length - 1] + 1;
          }
        } else {
          const wanted = expected[expectedIndex];
          if (wanted !== undefined && actual[0] === wanted[0] && actual[1].equals(wanted[1])) {
            matched = expectedIndex++;
          }
        }
        if (matched < 0) {
          serverError = new Error(`Unexpected Tarantool migration request ${requestCount + 1}`);
          socket.destroy();
          return;
        }
        consumed[matched] = true;
        requestCount++;
        const reply = responseFrame(sync, expected[matched][2]);
        const rangeUpdate = actual[0] === 0x0b && (
          actual[1].includes(Buffer.from('UPDATE "songs"')) ||
          actual[1].includes(Buffer.from('UPDATE "signed"'))
        );
        if (rangeUpdate && !delayedFirstRangeUpdate) {
          delayedFirstRangeUpdate = true;
          setTimeout(() => socket.write(reply), 1000);
        } else {
          socket.write(reply);
        }
      }
    });
  });
  await new Promise((resolve, reject) => {
    server.once('error', reject);
    server.listen(0, '127.0.0.1', resolve);
  });
  const port = server.address().port;
  const file = 'D/Tt/Tarantool_migration.integration.goose';
  console.log(`Goose integration run: ${file}`);
  const { directory, executable } = buildGooseProgram(file, 'gotro-tarantool-migration-');
  let status = 1;
  try {
    const child = spawn(executable, [], {
      cwd: root,
      env: { ...process.env, GOTRO_TARANTOOL_MIGRATION_TEST_PORT: String(port) },
      stdio: 'inherit',
    });
    status = await new Promise((resolve, reject) => {
      child.once('error', reject);
      child.once('close', (code) => resolve(code ?? 1));
    });
  } finally {
    for (const socket of sockets) socket.destroy();
    await new Promise((resolve) => server.close(resolve));
    rmSync(directory, { recursive: true, force: true });
  }
  if (status !== 0 || attempts < 5 || requestCount !== expected.length || serverError !== null) {
    if (requestCount !== expected.length) console.error(`Expected ${expected.length} Tarantool migration requests, got ${requestCount}`);
    if (attempts < 5) console.error(`Expected at least five Tarantool migration connections, got ${attempts}`);
    if (serverError !== null) console.error(`Unexpected Tarantool migration peer request: ${serverError.message}`);
    process.exitCode = status || 1;
  }
}

function redisCommand(...args) {
  const chunks = [Buffer.from(`*${args.length}\r\n`)];
  for (const value of args) {
    const bytes = Buffer.isBuffer(value) ? value : Buffer.from(value);
    chunks.push(Buffer.from(`$${bytes.length}\r\n`), bytes, Buffer.from('\r\n'));
  }
  return Buffer.concat(chunks);
}

function parseRedisCommand(buffer) {
  let offset = 0;
  const line = () => {
    const end = buffer.indexOf('\r\n', offset, 'ascii');
    if (end < 0) return null;
    const value = buffer.subarray(offset, end);
    offset = end + 2;
    return value;
  };
  if (buffer[offset++] !== 0x2A) throw new Error('Redis peer expected an array request');
  const countLine = line();
  if (countLine === null) return null;
  const count = Number(countLine.toString('ascii'));
  if (!Number.isSafeInteger(count) || count < 1 || count > 1000) throw new Error('Redis peer received an invalid argument count');
  const args = [];
  for (let index = 0; index < count; index++) {
    if (buffer[offset++] !== 0x24) throw new Error('Redis peer expected a bulk argument');
    const lengthLine = line();
    if (lengthLine === null) return null;
    const length = Number(lengthLine.toString('ascii'));
    if (!Number.isSafeInteger(length) || length < 0 || length > 67108864) throw new Error('Redis peer received an invalid argument length');
    if (buffer.length < offset + length + 2) return null;
    args.push(buffer.subarray(offset, offset + length));
    offset += length;
    if (buffer[offset++] !== 0x0D || buffer[offset++] !== 0x0A) throw new Error('Redis peer received a malformed bulk terminator');
  }
  return { args, length: offset };
}

async function runRedisIntegration() {
  const redisBulk = (value) => Buffer.from(`$${Buffer.byteLength(value)}\r\n${value}\r\n`);
  const expected = [
    ['AUTH', 'test-pass'],
    ['SELECT', '2'],
    ['SET', 'ns:value', Buffer.from('A\r\nB\0C')],
    ['GET', 'ns:value'],
    ['SET', 'ns:quoted', '"inside"'],
    ['GET', 'ns:quoted'],
    ['SET', 'ns:quote_only', '"""'],
    ['GET', 'ns:quote_only'],
    ['INCR', 'ns:count'],
    ['DECR', 'ns:count'],
    ['TTL', 'ns:missing'],
    ['LPUSH', 'ns:items', 'one'],
    ['RPUSH', 'ns:items', 'two'],
    ['LRANGE', 'ns:items', '0', '-1'],
    ['SET', 'ns:wrong_type_list', 'scalar'],
    ['LPUSH', 'ns:wrong_type_list', 'item'],
    ['LRANGE', 'ns:wrong_type_list', '0', '-1'],
    ['SETEX', 'ns:invalid_ttl', '0', 'value'],
    ['LRANGE', 'ns:error', '0', '-1'],
    ['GET', 'ns:missing'],
    ['SETEX', 'ns:temporary', '30', '-7'],
    ['SET', 'ns:integer', '123'],
    ['GET', 'ns:integer'],
    ['SET', 'ns:invalid_integer', 'not-an-int'],
    ['GET', 'ns:invalid_integer'],
    ['GET', 'ns:missing_integer'],
    ['SET', 'ns:map', '{"a":"one"}'],
    ['GET', 'ns:map'],
    ['SET', 'ns:numeric_map', '{"count":42}'],
    ['GET', 'ns:numeric_map'],
    ['GET', 'ns:numeric_map'],
    ['SET', 'ns:float_map', '{"ratio":1.25}'],
    ['GET', 'ns:float_map'],
    ['SETEX', 'ns:flag_map', '30', '{"active":true}'],
    ['GET', 'ns:flag_map'],
    ['GET', 'ns:flag_map'],
    ['SET', 'ns:invalid_map', '{"count":true}'],
    ['GET', 'ns:invalid_map'],
    ['SET', 'ns:dynamic_map', '{"name":"Ada","active":true,"nested":{"items":["x",9,null]}}'],
    ['GET', 'ns:dynamic_map'],
    ['SET', 'ns:dynamic_map', '{"active":true,"count":7,"name":"Ada","nested":{"count":2,"items":["x",9,null],"score":1.25}}'],
    ['GET', 'ns:dynamic_map'],
    ['SETEX', 'ns:dynamic_map', '30', '{"name":"Ada","active":true,"nested":{"items":["x",9,null]}}'],
    ['TTL', 'ns:dynamic_map'],
    ['SETEX', 'ns:dynamic_map', '30', '{"active":true,"count":7,"name":"Ada","nested":{"count":2,"items":["x",9,null],"score":1.25}}'],
    ['TTL', 'ns:dynamic_map'],
    ['SET', 'ns:dynamic_not_object', '[1,2]'],
    ['GET', 'ns:dynamic_not_object'],
    ['GET', 'ns:dynamic_not_object'],
    ['SET', 'ns:dynamic_invalid', '{"broken":'],
    ['GET', 'ns:dynamic_invalid'],
    ['GET', 'ns:dynamic_invalid'],
    ['GET', 'ns:missing_dynamic_map'],
    ['GET', 'ns:missing_dynamic_map'],
    ['DEL', 'ns:value'],
    ['GET', 'ns:drop'],
    ['AUTH', 'test-pass'],
    ['SELECT', '2'],
    ['SET', 'ns:recovered', 'ok'],
  ].map((args) => redisCommand(...args));
  const responses = [
    '+OK\r\n', '+OK\r\n', '+OK\r\n', '$6\r\nA\r\nB\0C\r\n',
    '+OK\r\n', '$8\r\n"inside"\r\n', '+OK\r\n', '$3\r\n"""\r\n',
    ':42\r\n', ':-2\r\n', ':-2\r\n', ':1\r\n', ':2\r\n',
    '*2\r\n$3\r\none\r\n$3\r\ntwo\r\n', '+OK\r\n',
    '-WRONGTYPE Operation against a key holding the wrong kind of value\r\n',
    '-WRONGTYPE Operation against a key holding the wrong kind of value\r\n',
    "-ERR invalid expire time in 'setex' command\r\n", '-ERR test list error\r\n',
    '$-1\r\n', '+OK\r\n',
    '+OK\r\n', '$3\r\n123\r\n', '+OK\r\n', '$10\r\nnot-an-int\r\n', '$-1\r\n',
    '+OK\r\n', '$11\r\n{"a":"one"}\r\n',
    '+OK\r\n', '$12\r\n{"count":42}\r\n', '$12\r\n{"count":42}\r\n',
    '+OK\r\n', '$14\r\n{"ratio":1.25}\r\n',
    '+OK\r\n', '$15\r\n{"active":true}\r\n', '$15\r\n{"active":true}\r\n',
    '+OK\r\n', '$14\r\n{"count":true}\r\n',
    '+OK\r\n', redisBulk('{"name":"Ada","active":true,"nested":{"items":["x",9,null]}}'),
    '+OK\r\n', redisBulk('{"active":true,"count":7,"name":"Ada","nested":{"count":2,"items":["x",9,null],"score":1.25}}'),
    '+OK\r\n', ':30\r\n', '+OK\r\n', ':30\r\n',
    '+OK\r\n', redisBulk('[1,2]'), redisBulk('[1,2]'),
    '+OK\r\n', redisBulk('{"broken":'), redisBulk('{"broken":'), '$-1\r\n', '$-1\r\n', ':1\r\n',
    null, '+OK\r\n', '+OK\r\n', '+OK\r\n',
  ].map((value) => value === null ? null : Buffer.from(value));
  const sockets = new Set();
  let queryCount = 0;
  let serverError = null;
  const server = net.createServer((socket) => {
    sockets.add(socket);
    socket.once('close', () => sockets.delete(socket));
    socket.on('error', (error) => {
      if (error.code !== 'ECONNRESET' && error.code !== 'EPIPE') serverError = error;
    });
    let pending = Buffer.alloc(0);
    socket.on('data', (chunk) => {
      pending = Buffer.concat([pending, chunk]);
      try {
        while (pending.length > 0) {
          const parsed = parseRedisCommand(pending);
          if (parsed === null) return;
          if (queryCount >= expected.length || !pending.subarray(0, parsed.length).equals(expected[queryCount])) {
            throw new Error(`Redis request ${queryCount + 1} did not match the reviewed RESP2 frame`);
          }
          pending = pending.subarray(parsed.length);
          const response = responses[queryCount];
          queryCount++;
          if (response === null) {
            socket.destroy();
            return;
          }
          socket.write(response);
        }
      } catch (error) {
        serverError = error;
        socket.destroy();
      }
    });
  });
  await new Promise((resolve, reject) => {
    server.once('error', reject);
    server.listen(0, '127.0.0.1', resolve);
  });
  const port = server.address().port;
  const file = 'D/Rd/Redis_integration.goose';
  console.log(`Goose integration run: ${file}`);
  let status = 1;
  try {
    const child = spawn(goose, ['run', file], {
      cwd: root,
      env: { ...process.env, GOTRO_REDIS_TEST_PORT: String(port) },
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
  if (status !== 0 || queryCount !== expected.length || serverError !== null) {
    if (queryCount !== expected.length) console.error(`Expected ${expected.length} Redis commands, got ${queryCount}`);
    if (serverError !== null) console.error(`Unexpected Redis peer error: ${serverError.message}`);
    process.exitCode = status || 1;
  }
}

async function runRedisPoolIntegration() {
  const sockets = new Set();
  const bulk = (value) => {
    const bytes = Buffer.from(value);
    return Buffer.concat([Buffer.from(`$${bytes.length}\r\n`), bytes, Buffer.from('\r\n')]);
  };
  let connectionCount = 0;
  let authCount = 0;
  let selectCount = 0;
  let commandCount = 0;
  let activeCommands = 0;
  let maximumActiveCommands = 0;
  let serverError = null;
  const peerEvents = [];
  const expectedNested = Buffer.from('*2\r\n$3\r\none\r\n$3\r\ntwo\r\n');
  const server = net.createServer((socket) => {
    connectionCount++;
    const state = { phase: 0, pending: Buffer.alloc(0) };
    sockets.add(socket);
    socket.once('close', () => sockets.delete(socket));
    socket.on('error', (error) => {
      if (!['ECONNRESET', 'EPIPE', 'ECONNABORTED'].includes(error.code)) serverError ??= error;
    });
    socket.on('data', (chunk) => {
      state.pending = Buffer.concat([state.pending, chunk]);
      try {
        while (state.pending.length > 0) {
          const parsed = parseRedisCommand(state.pending);
          if (parsed === null) return;
          const args = parsed.args.map((value) => value.toString('utf8'));
          state.pending = state.pending.subarray(parsed.length);
          if (state.phase === 0) {
            peerEvents.push('AUTH');
            if (args.length !== 2 || args[0] !== 'AUTH' || args[1] !== 'pool-pass') {
              throw new Error('Redis pool did not authenticate a new connection first');
            }
            authCount++;
            state.phase++;
            socket.write('+OK\r\n');
            continue;
          }
          if (state.phase === 1) {
            peerEvents.push('SELECT');
            if (args.length !== 2 || args[0] !== 'SELECT' || args[1] !== '3') {
              throw new Error('Redis pool did not select database 3 after AUTH');
            }
            selectCount++;
            state.phase++;
            socket.write('+OK\r\n');
            continue;
          }
          peerEvents.push(`COMMAND:${args[0]}`);
          commandCount++;
          if (args[0] === 'LRANGE' && args.length === 4) {
            socket.write(expectedNested);
            continue;
          }
          if (args[0] !== 'PING') throw new Error(`Redis pool sent unexpected command ${args[0]}`);
          const value = args[1] ?? '';
          if (value === 'timeout') continue;
          if (value === 'malformed') {
            socket.write('$2\r\nokXX');
            continue;
          }
          if (['a', 'b', 'c', 'd'].includes(value)) {
            activeCommands++;
            maximumActiveCommands = Math.max(maximumActiveCommands, activeCommands);
            const delay = value === 'c' ? 25 : 220;
            setTimeout(() => {
              activeCommands--;
              if (!socket.destroyed) socket.write(bulk(value));
            }, delay);
            continue;
          }
          if (value.length > 0) socket.write(bulk(value));
          else socket.write('+PONG\r\n');
        }
      } catch (error) {
        serverError ??= error;
        socket.destroy();
      }
    });
  });
  await new Promise((resolve, reject) => {
    server.once('error', reject);
    server.listen(0, '127.0.0.1', resolve);
  });
  let databaseHost = 'localhost.localdomain';
  try {
    await lookup(databaseHost, { family: 4 });
  } catch {
    databaseHost = 'localhost';
  }

  let directory = null;
  let built = null;
  const apps = [];
  const reservePort = () => new Promise((resolve, reject) => {
    const reservation = net.createServer();
    reservation.once('error', reject);
    reservation.listen(0, '127.0.0.1', () => {
      const port = reservation.address().port;
      reservation.close((error) => error ? reject(error) : resolve(port));
    });
  });
  const startGoose = async (poolSize, waiterLimit) => {
    const port = await reservePort();
    let closeChild;
    const closed = new Promise((resolve) => { closeChild = resolve; });
    const child = spawn(built.executable, [], {
      cwd: root,
      env: {
        ...process.env,
        GOTRO_REDIS_POOL_DB_HOST: databaseHost,
        GOTRO_REDIS_POOL_DB_PORT: String(server.address().port),
        GOTRO_REDIS_POOL_HTTP_PORT: String(port),
        GOTRO_REDIS_POOL_SIZE: String(poolSize),
        GOTRO_REDIS_POOL_WAITERS: String(waiterLimit),
      },
      stdio: 'inherit',
    });
    child.once('error', (error) => { serverError ??= error; closeChild(1); });
    child.once('close', (code) => closeChild(code ?? 1));
    const app = {
      child,
      closed,
      port,
      stopped: false,
      request: (pathname) => new Promise((resolve, reject) => {
        const req = httpServer.request({ hostname: '127.0.0.1', port, path: pathname, method: 'GET' }, (res) => {
          const chunks = [];
          res.on('data', (chunk) => chunks.push(chunk));
          res.on('end', () => resolve({ status: res.statusCode, body: Buffer.concat(chunks) }));
        });
        req.setTimeout(5000, () => req.destroy(new Error('Redis pool HTTP request timed out')));
        req.once('error', reject);
        req.end();
      }),
    };
    apps.push(app);
    const readyDeadline = Date.now() + 10000;
    let ready = false;
    while (!ready && Date.now() < readyDeadline) {
      try {
        const health = await app.request('/health');
        ready = health.status === 200 && health.body.toString('utf8') === 'ready';
      } catch {
        await new Promise((resolve) => setTimeout(resolve, 40));
      }
      if (child.exitCode !== null) break;
    }
    if (!ready) throw new Error('Redis pool HTTP test server did not become ready');
    return app;
  };
  const stopGoose = async (app) => {
    if (!app || app.stopped) return;
    if (app.child.exitCode === null && app.child.signalCode === null) app.child.kill('SIGTERM');
    const status = await Promise.race([
      app.closed,
      new Promise((resolve) => setTimeout(() => resolve(1), 5000)),
    ]);
    app.stopped = true;
    if (status !== 0) throw new Error(`Redis pool Goose server exited with status ${status}`);
  };
  const waitFor = async (description, predicate, app, timeoutMs = 5000) => {
    const deadline = Date.now() + timeoutMs;
    while (Date.now() < deadline) {
      if (predicate()) return;
      if (app.child.exitCode !== null) {
        throw new Error(`Redis pool server exited while waiting for ${description} (${app.child.exitCode})`);
      }
      await new Promise((resolve) => setTimeout(resolve, 10));
    }
    throw new Error(`Timed out waiting for ${description}`);
  };
  const assertStatus = (result, status, label) => {
    if (result.status !== status) {
      throw new Error(`${label} returned HTTP ${result.status}: ${result.body.toString('utf8')}; Redis peer connections=${connectionCount}, AUTH=${authCount}, SELECT=${selectCount}, commands=${commandCount}, events=${peerEvents.join(',')}${serverError ? `, peer error=${serverError.message}` : ''}`);
    }
  };
  try {
    const file = 'D/Rd/Redis_pool.integration.goose';
    console.log(`Goose integration run: ${file}`);
    built = buildGooseProgram(file, 'gotro-redis-pool-');
    directory = built.directory;
    let app = await startGoose(2, 1);

    const simple = await app.request('/simple');
    assertStatus(simple, 200, 'RESP2 simple reply');
    if (!simple.body.equals(Buffer.from('+PONG\r\n'))) throw new Error('Redis pool changed the simple RESP2 reply bytes');
    const nested = await app.request('/nested');
    assertStatus(nested, 200, 'nested RESP2 reply');
    if (!nested.body.equals(expectedNested)) throw new Error('Redis pool changed the nested RESP2 reply bytes');

    const delayedA = app.request('/delay/a');
    const delayedB = app.request('/delay/b');
    await waitFor('two concurrent Redis commands', () => activeCommands === 2, app);
    const delayedC = app.request('/delay/c');
    const queueDeadline = Date.now() + 3000;
    let queued = false;
    while (!queued && Date.now() < queueDeadline) {
      const stats = await app.request('/stats');
      queued = stats.status === 200 && stats.body.toString('utf8') === '1';
      if (!queued) await new Promise((resolve) => setTimeout(resolve, 10));
    }
    if (!queued) throw new Error('Redis pool did not place the third ticket in its bounded FIFO');
    const overflow = await app.request('/delay/d');
    assertStatus(overflow, 503, 'Redis pool waiter overflow');
    const delayedResults = await Promise.all([delayedA, delayedB, delayedC]);
    for (let index = 0; index < delayedResults.length; index++) {
      assertStatus(delayedResults[index], 200, `queued command ${index + 1}`);
      const name = ['a', 'b', 'c'][index];
      if (!delayedResults[index].body.equals(bulk(name))) throw new Error(`Redis pool returned the wrong reply for ${name}`);
    }

    await stopGoose(app);
    app = await startGoose(1, 1);
    let connectionsBefore = connectionCount;
    const timedOut = await app.request('/timeout');
    assertStatus(timedOut, 504, 'Redis pool socket timeout');
    if (connectionCount !== connectionsBefore + 1) {
      throw new Error('Redis timeout case did not create exactly one command connection');
    }
    connectionsBefore = connectionCount;
    const timeoutRecovery = await app.request('/recover');
    assertStatus(timeoutRecovery, 200, 'Redis pool reconnect after timeout');
    if (!timeoutRecovery.body.equals(bulk('recovered')) || connectionCount !== connectionsBefore + 1) {
      throw new Error('Redis pool did not reconnect once after a timed-out command');
    }

    connectionsBefore = connectionCount;
    const malformed = await app.request('/malformed');
    assertStatus(malformed, 502, 'malformed RESP2 reply');
    const malformedRecovery = await app.request('/recover');
    assertStatus(malformedRecovery, 200, 'Redis pool reconnect after malformed reply');
    if (!malformedRecovery.body.equals(bulk('recovered')) || connectionCount !== connectionsBefore + 1) {
      throw new Error('Redis pool did not reconnect once after a malformed reply');
    }
    if (maximumActiveCommands < 2 || authCount !== connectionCount || selectCount !== connectionCount
      || commandCount !== 9 || serverError !== null) {
      throw new Error(`Redis pool verification mismatch: connections=${connectionCount}, AUTH=${authCount}, SELECT=${selectCount}, commands=${commandCount}, maxConcurrent=${maximumActiveCommands}${serverError ? ` (${serverError.message})` : ''}`);
    }

    await stopGoose(app);
  } finally {
    for (const app of apps) {
      if (!app.stopped && app.child.exitCode === null && app.child.signalCode === null) {
        app.child.kill('SIGTERM');
        await Promise.race([app.closed, new Promise((resolve) => setTimeout(resolve, 2000))]);
      }
    }
    for (const socket of sockets) socket.destroy();
    await new Promise((resolve) => server.close(resolve));
    if (directory) rmSync(directory, { recursive: true, force: true });
  }
}

async function runRedisClusterIntegration() {
  const peers = new Map();
  const endpoint = (name) => `127.0.0.1:${peers.get(name).server.address().port}`;
  const bulk = (value) => {
    const bytes = Buffer.from(value);
    return Buffer.concat([Buffer.from(`$${bytes.length}\r\n`), bytes, Buffer.from('\r\n')]);
  };
  const array = (...values) => Buffer.concat([
    Buffer.from(`*${values.length}\r\n`),
    ...values.map((value) => bulk(value)),
  ]);
  const respArray = (...values) => Buffer.concat([Buffer.from(`*${values.length}\r\n`), ...values]);
  const respInteger = (value) => Buffer.from(`:${value}\r\n`);
  const redisClusterSlot = (value) => {
    const key = Buffer.from(value);
    let hashKey = key;
    const open = key.indexOf(0x7B);
    if (open >= 0) {
      const close = key.indexOf(0x7D, open + 1);
      if (close > open + 1) hashKey = key.subarray(open + 1, close);
    }
    let crc = 0;
    for (const byte of hashKey) {
      crc ^= byte << 8;
      for (let bit = 0; bit < 8; bit++) {
        crc = (crc & 0x8000) !== 0 ? ((crc << 1) ^ 0x1021) & 0xFFFF : (crc << 1) & 0xFFFF;
      }
    }
    return crc & 0x3FFF;
  };
  const topologyOwners = Array.from({ length: 16384 }, () => 'seed');
  const topologyTargetSlot = redisClusterSlot('topology-target');
  const topologyArraySlot = redisClusterSlot('topology-array');
  if (topologyTargetSlot === topologyArraySlot) throw new Error('Redis topology fixture keys share a slot');
  topologyOwners[topologyTargetSlot] = 'target';
  topologyOwners[topologyArraySlot] = 'array';
  const topologyResponse = () => {
    const ranges = [];
    let start = 0;
    for (let slot = 1; slot <= topologyOwners.length; slot++) {
      if (slot < topologyOwners.length && topologyOwners[slot] === topologyOwners[start]) continue;
      const name = topologyOwners[start];
      const [, port] = endpoint(name).split(':');
      const node = respArray(
        bulk('127.0.0.1'), respInteger(Number(port)), bulk(`${name}-node-id`),
      );
      ranges.push(respArray(respInteger(start), respInteger(slot - 1), node));
      start = slot;
    }
    return Buffer.concat([Buffer.from(`*${ranges.length}\r\n`), ...ranges]);
  };
  const topologyShardsResponse = () => {
    const ranges = [];
    let start = 0;
    for (let slot = 1; slot <= topologyOwners.length; slot++) {
      if (slot < topologyOwners.length && topologyOwners[slot] === topologyOwners[start]) continue;
      const name = topologyOwners[start];
      const [, port] = endpoint(name).split(':');
      const node = (role, nodePort, endpointName) => respArray(
        bulk('health'), bulk('online'),
        bulk('port'), respInteger(Number(nodePort)),
        bulk('role'), bulk(role),
        bulk('endpoint'), bulk(endpointName),
        bulk('ip'), bulk('127.0.0.1'),
        bulk('id'), bulk(`${name}-${role}-node-id`),
      );
      const nodes = respArray(
        node('replica', Number(port) + 100, 'unreachable.invalid'),
        node('master', Number(port), ''),
      );
      const slots = respArray(respInteger(start), respInteger(slot - 1));
      // Return nodes before slots to exercise unordered RESP2 map keys.
      ranges.push(respArray(bulk('nodes'), nodes, bulk('slots'), slots));
      start = slot;
    }
    return Buffer.concat([Buffer.from(`*${ranges.length}\r\n`), ...ranges]);
  };
  const peer = (name, respond) => {
    const state = { name, requests: [], sockets: new Set(), connectionCount: 0, error: null, server: null };
    state.server = net.createServer((socket) => {
      const connection = { asking: false };
      state.connectionCount++;
      state.sockets.add(socket);
      socket.once('close', () => state.sockets.delete(socket));
      socket.on('error', (error) => {
        if (error.code !== 'ECONNRESET' && error.code !== 'EPIPE') state.error = error;
      });
      let pending = Buffer.alloc(0);
      socket.on('data', (chunk) => {
        pending = Buffer.concat([pending, chunk]);
        try {
          while (pending.length > 0) {
            const parsed = parseRedisCommand(pending);
            if (parsed === null) return;
            const args = parsed.args.map((value) => value.toString('utf8'));
            state.requests.push(args);
            pending = pending.subarray(parsed.length);
            socket.write(respond(args, connection));
          }
        } catch (error) {
          state.error = error;
          socket.destroy();
        }
      });
    });
    peers.set(name, state);
    return state;
  };

  let shardQueries = 0;
  peer('seed', (args) => {
    if (args[0] === 'CLUSTER' && args[1] === 'SHARDS' && args.length === 2) {
      shardQueries++;
      if (shardQueries === 1) return topologyShardsResponse();
      return `-ERR Unknown subcommand or wrong number of arguments for 'SHARDS'. Try CLUSTER HELP.\r\n`;
    }
    if (args[0] === 'CLUSTER' && args[1] === 'SLOTS' && args.length === 2) return topologyResponse();
    const key = args[1];
    if (key === undefined) throw new Error(`Redis seed received unexpected command ${args[0]}`);
    if (args[0] === 'GET' && ['moved', 'after-moved', 'ask', 'after-ask'].includes(key)) {
      return `-MOVED ${redisClusterSlot(key)} ${endpoint('target')}\r\n`;
    }
    if (args[0] === 'GET' && ['after-array-moved', 'after-array-ask', 'redirect-loop'].includes(key)) {
      return `-MOVED ${redisClusterSlot(key)} ${endpoint('array')}\r\n`;
    }
    if (args[0] === 'LRANGE' && ['array-moved', 'array-ask'].includes(key)) {
      return `-MOVED ${redisClusterSlot(key)} ${endpoint('target')}\r\n`;
    }
    throw new Error(`Redis seed received unexpected command ${args.join(' ')}`);
  });
  peer('target', (args) => {
    if (args[0] === 'GET' && args[1] === 'topology-target') return bulk('target-from-topology');
    if (args[0] === 'GET' && args[1] === 'moved') return bulk('moved-ok');
    if (args[0] === 'GET' && args[1] === 'after-moved') return bulk('moved-node');
    if (args[0] === 'GET' && args[1] === 'ask') return `-ASK ${redisClusterSlot(args[1])} ${endpoint('ask')}\r\n`;
    if (args[0] === 'GET' && args[1] === 'after-ask') return bulk('moved-node');
    if (args[0] === 'LRANGE' && args[1] === 'array-moved') return `-MOVED ${redisClusterSlot(args[1])} ${endpoint('array')}\r\n`;
    if (args[0] === 'LRANGE' && args[1] === 'array-ask') return `-ASK ${redisClusterSlot(args[1])} ${endpoint('ask')}\r\n`;
    throw new Error(`Redis target received unexpected command ${args.join(' ')}`);
  });
  peer('ask', (args, connection) => {
    if (args[0] === 'ASKING' && args.length === 1 && !connection.asking) {
      connection.asking = true;
      return '+OK\r\n';
    }
    if (!connection.asking) throw new Error('Redis ASK target command was not preceded by ASKING');
    connection.asking = false;
    if (args[0] === 'GET' && args[1] === 'ask') return bulk('ask-ok');
    if (args[0] === 'LRANGE' && args[1] === 'array-ask') return array('ask-one', 'ask-two');
    throw new Error(`Redis ASK target received unexpected command ${args.join(' ')}`);
  });
  peer('array', (args) => {
    if (args[0] === 'GET' && args[1] === 'topology-array') return bulk('array-from-topology');
    if (args[0] === 'LRANGE' && args[1] === 'array-moved') return array('one', 'two');
    if (args[0] === 'GET' && args[1] === 'after-array-moved') return bulk('array-node');
    if (args[0] === 'GET' && args[1] === 'after-array-ask') return bulk('array-node');
    if (args[0] === 'GET' && args[1] === 'redirect-loop') return `-MOVED ${redisClusterSlot(args[1])} ${endpoint('seed')}\r\n`;
    throw new Error(`Redis array node received unexpected command ${args.join(' ')}`);
  });

  await Promise.all([...peers.values()].map((state) => new Promise((resolve, reject) => {
    state.server.once('error', reject);
    state.server.listen(0, '127.0.0.1', resolve);
  })));
  const seedPort = peers.get('seed').server.address().port;
  const file = 'D/Rd/Redis_cluster_integration.goose';
  console.log(`Goose integration run: ${file}`);
  let status = 1;
  try {
    const child = spawn(goose, ['run', file], {
      cwd: root,
      env: { ...process.env, GOTRO_REDIS_CLUSTER_SEED_PORT: String(seedPort) },
      stdio: 'inherit',
    });
    status = await new Promise((resolve, reject) => {
      child.once('error', reject);
      child.once('close', (code) => resolve(code ?? 1));
    });
  } finally {
    for (const state of peers.values()) {
      for (const socket of state.sockets) socket.destroy();
    }
    await Promise.all([...peers.values()].map((state) => new Promise((resolve) => state.server.close(resolve))));
  }
  const failedPeer = [...peers.values()].find((state) => state.error !== null);
  const askingCommands = peers.get('ask').requests.map((args) => args.join(' '));
  const loopCommands = [...peers.values()]
    .flatMap((state) => state.requests)
    .filter((args) => args[0] === 'GET' && args[1] === 'redirect-loop');
  const routeLogsValid = JSON.stringify(askingCommands) === JSON.stringify([
    'ASKING', 'GET ask', 'ASKING', 'LRANGE array-ask 0 -1',
  ]) && loopCommands.length === 9;
  const movedCommandsAtSeed = peers.get('seed').requests.filter((args) => args[0] === 'GET' && args[1] === 'moved').length;
  const movedCommandsAtTarget = peers.get('target').requests.filter((args) => args[0] === 'GET' && args[1] === 'moved').length;
  const movedSlotCached = movedCommandsAtSeed === 1 && movedCommandsAtTarget === 3;
  const slotsQueries = peers.get('seed').requests.filter((args) => args[0] === 'CLUSTER' && args[1] === 'SLOTS').length;
  const shardsRequests = peers.get('seed').requests.filter((args) => args[0] === 'CLUSTER' && args[1] === 'SHARDS').length;
  const topologyTargetCommands = peers.get('target').requests.filter((args) => args[0] === 'GET' && args[1] === 'topology-target').length;
  const topologyArrayCommands = peers.get('array').requests.filter((args) => args[0] === 'GET' && args[1] === 'topology-array').length;
  const topologyRoutesValid = shardsRequests === 2 && slotsQueries === 1
    && topologyTargetCommands === 3 && topologyArrayCommands === 2;
  const connectionsReused = peers.get('seed').connectionCount === 2
    && peers.get('target').connectionCount === 2
    && peers.get('array').connectionCount === 2
    && peers.get('ask').connectionCount === 1;
  if (status !== 0 || failedPeer || !routeLogsValid || !connectionsReused || !movedSlotCached || !topologyRoutesValid) {
    if (failedPeer) console.error(`Unexpected Redis ${failedPeer.name} peer error: ${failedPeer.error.message}`);
    if (!routeLogsValid) {
      console.error(`Redis redirect test logs differ: ASKING=${JSON.stringify(askingCommands)} loopRequests=${loopCommands.length}`);
    }
    if (!connectionsReused) {
      const counts = [...peers.values()].map((state) => `${state.name}=${state.connectionCount}`).join(' ');
      console.error(`Redis endpoint connections were not reused: ${counts}`);
    }
    if (!movedSlotCached) {
      console.error(`Redis MOVED slot was not reused: seed=${movedCommandsAtSeed} target=${movedCommandsAtTarget}`);
    }
    if (!topologyRoutesValid) {
      console.error(`Redis topology discovery/cache differed: SHARDS=${shardsRequests} SLOTS=${slotsQueries} target=${topologyTargetCommands} array=${topologyArrayCommands}`);
    }
    process.exitCode = status || 1;
  }
}

async function runRedisClusterPoolIntegration() {
  const peers = new Map();
  let clusterNodeHost = 'localhost.localdomain';
  try {
    await lookup(clusterNodeHost, { family: 4 });
  } catch {
    clusterNodeHost = 'localhost';
  }
  const endpoint = (name) => `${clusterNodeHost}:${peers.get(name).server.address().port}`;
  const bulk = (value) => {
    const bytes = Buffer.from(value);
    return Buffer.concat([Buffer.from(`$${bytes.length}\r\n`), bytes, Buffer.from('\r\n')]);
  };
  const integer = (value) => Buffer.from(`:${value}\r\n`);
  const array = (...values) => Buffer.concat([Buffer.from(`*${values.length}\r\n`), ...values]);
  const redisClusterSlot = (value) => {
    const key = Buffer.from(value);
    let hashKey = key;
    const open = key.indexOf(0x7B);
    if (open >= 0) {
      const close = key.indexOf(0x7D, open + 1);
      if (close > open + 1) hashKey = key.subarray(open + 1, close);
    }
    let crc = 0;
    for (const byte of hashKey) {
      crc ^= byte << 8;
      for (let bit = 0; bit < 8; bit++) {
        crc = (crc & 0x8000) !== 0 ? ((crc << 1) ^ 0x1021) & 0xFFFF : (crc << 1) & 0xFFFF;
      }
    }
    return crc & 0x3FFF;
  };
  const topology = () => array(array(
    bulk('slots'), array(integer(0), integer(16383)),
    bulk('nodes'), array(array(
      bulk('health'), bulk('online'),
      bulk('port'), integer(peers.get('seed').server.address().port),
      bulk('role'), bulk('master'),
      bulk('endpoint'), bulk(''),
      bulk('ip'), bulk(clusterNodeHost),
      bulk('id'), bulk('seed-node-id'),
    )),
  ));
  let activeCommands = 0;
  let maximumActiveCommands = 0;
  let authCount = 0;
  let serverError = null;
  const peer = (name, respond) => {
    const state = { name, requests: [], sockets: new Set(), connectionCount: 0, error: null, server: null };
    state.server = net.createServer((socket) => {
      const connection = { phase: 0, asking: false };
      state.connectionCount++;
      state.sockets.add(socket);
      socket.once('close', () => state.sockets.delete(socket));
      socket.on('error', (error) => {
        if (!['ECONNRESET', 'EPIPE', 'ECONNABORTED'].includes(error.code)) state.error ??= error;
      });
      let pending = Buffer.alloc(0);
      socket.on('data', (chunk) => {
        pending = Buffer.concat([pending, chunk]);
        try {
          while (pending.length > 0) {
            const parsed = parseRedisCommand(pending);
            if (parsed === null) return;
            const args = parsed.args.map((value) => value.toString('utf8'));
            pending = pending.subarray(parsed.length);
            state.requests.push(args);
            if (connection.phase === 0) {
              if (args.length !== 2 || args[0] !== 'AUTH' || args[1] !== 'cluster-pass') {
                throw new Error(`Redis ${name} expected AUTH on a new connection`);
              }
              authCount++;
              connection.phase++;
              socket.write('+OK\r\n');
              continue;
            }
            const result = respond(args, connection, socket);
            if (result !== null) socket.write(result);
          }
        } catch (error) {
          state.error ??= error;
          socket.destroy();
        }
      });
    });
    peers.set(name, state);
    return state;
  };

  peer('seed', (args, connection, socket) => {
    if (args[0] === 'CLUSTER' && args[1] === 'SHARDS' && args.length === 2) return topology();
    if (args[0] === 'PING' && args.length === 1) return '+PONG\r\n';
    if (args[0] === 'MGET' && args[1] === 'multi:{same}:left' && args[2] === 'multi:{same}:right') {
      return array(bulk('left'), bulk('right'));
    }
    if (args[0] !== 'GET' || args.length !== 2) throw new Error(`Unexpected seed command ${args.join(' ')}`);
    const key = args[1];
    if (key === 'pool:{moved}:value') return `-MOVED ${redisClusterSlot(key)} ${endpoint('target')}\r\n`;
    if (key === 'pool:{ask}:value') return `-ASK ${redisClusterSlot(key)} ${endpoint('target')}\r\n`;
    if (key === 'timeout') return null;
    if (key.startsWith('delay-')) {
      activeCommands++;
      maximumActiveCommands = Math.max(maximumActiveCommands, activeCommands);
      setTimeout(() => {
        activeCommands--;
        if (!socket.destroyed) socket.write(bulk(key));
      }, 220);
      return null;
    }
    if (key === 'recover') return bulk('recovered');
    throw new Error(`Unexpected seed key ${key}`);
  });
  peer('target', (args, connection) => {
    if (args[0] === 'ASKING' && args.length === 1 && !connection.asking) {
      connection.asking = true;
      return '+OK\r\n';
    }
    if (args[0] !== 'GET' || args.length !== 2) throw new Error(`Unexpected target command ${args.join(' ')}`);
    if (args[1] === 'pool:{moved}:value') return bulk('moved-ok');
    if (args[1] === 'pool:{ask}:value' && connection.asking) {
      connection.asking = false;
      return bulk('ask-ok');
    }
    throw new Error(`Unexpected target key or missing ASKING: ${args[1]}`);
  });

  await Promise.all([...peers.values()].map((state) => new Promise((resolve, reject) => {
    state.server.once('error', reject);
    state.server.listen(0, '127.0.0.1', resolve);
  })));

  let built = null;
  let directory = null;
  let app = null;
  const reservePort = () => new Promise((resolve, reject) => {
    const reservation = net.createServer();
    reservation.once('error', reject);
    reservation.listen(0, '127.0.0.1', () => {
      const port = reservation.address().port;
      reservation.close((error) => error ? reject(error) : resolve(port));
    });
  });
  const startGoose = async (poolSize = '2') => {
    let lastStartError = '';
    for (let attempt = 0; attempt < 10; attempt++) {
      const port = await reservePort();
      let closeChild;
      const closed = new Promise((resolve) => { closeChild = resolve; });
      let childOutput = '';
      const child = spawn(built.executable, [], {
        cwd: root,
        env: {
          ...process.env,
          GOTRO_REDIS_CLUSTER_POOL_SEED_PORT: String(peers.get('seed').server.address().port),
          GOTRO_REDIS_CLUSTER_POOL_HTTP_PORT: String(port),
          GOTRO_REDIS_CLUSTER_POOL_SIZE: poolSize,
          GOTRO_REDIS_CLUSTER_POOL_WAITERS: '1',
        },
        stdio: ['ignore', 'pipe', 'pipe'],
      });
      child.stdout.setEncoding('utf8');
      child.stderr.setEncoding('utf8');
      child.stdout.on('data', (chunk) => {
        childOutput = (childOutput + chunk).slice(-2048);
        process.stdout.write(chunk);
      });
      child.stderr.on('data', (chunk) => {
        childOutput = (childOutput + chunk).slice(-2048);
        process.stderr.write(chunk);
      });
      child.once('error', (error) => { serverError ??= error; closeChild(1); });
      child.once('close', (code) => closeChild(code ?? 1));
      const instance = {
        child,
        closed,
        port,
        stopped: false,
        request: (pathname) => new Promise((resolve, reject) => {
          const req = httpServer.request({ hostname: '127.0.0.1', port, path: pathname, method: 'GET' }, (res) => {
            const chunks = [];
            res.on('data', (chunk) => chunks.push(chunk));
            res.on('end', () => resolve({ status: res.statusCode, body: Buffer.concat(chunks) }));
          });
          req.setTimeout(5000, () => req.destroy(new Error('Redis Cluster pool HTTP request timed out')));
          req.once('error', reject);
          req.end();
        }),
      };
      const deadline = Date.now() + 10000;
      let ready = false;
      while (!ready && Date.now() < deadline) {
        try {
          const health = await instance.request('/health');
          ready = health.status === 200 && health.body.toString('utf8') === 'ready';
        } catch {
          await new Promise((resolve) => setTimeout(resolve, 40));
        }
        if (child.exitCode !== null || child.signalCode !== null) break;
      }
      if (ready) return instance;

      if (child.exitCode === null && child.signalCode === null) {
        child.kill('SIGTERM');
        const result = await Promise.race([
          closed,
          new Promise((resolve) => setTimeout(() => resolve(null), 2000)),
        ]);
        if (result === null) {
          child.kill('SIGKILL');
          await closed;
        }
      } else {
        await closed;
      }
      lastStartError = `port ${port}: ${childOutput || `child exited ${child.exitCode ?? child.signalCode}`}`;
      if (!/address already in use/i.test(childOutput)) {
        throw new Error(`Redis Cluster pool HTTP test server did not become ready (${lastStartError})`);
      }
    }
    throw new Error(`Redis Cluster pool HTTP test server could not acquire a free port after 10 attempts (${lastStartError})`);
  };
  const stopGoose = async () => {
    if (!app || app.stopped) return;
    if (app.child.exitCode === null && app.child.signalCode === null) app.child.kill('SIGTERM');
    const code = await Promise.race([
      app.closed,
      new Promise((resolve) => setTimeout(() => resolve(1), 5000)),
    ]);
    app.stopped = true;
    if (code !== 0) throw new Error(`Redis Cluster pool Goose server exited with status ${code}`);
  };
  const assertStatus = (result, status, label) => {
    if (result.status !== status) {
      const peerLogs = [...peers.values()].map((state) => `${state.name}:${state.requests.map((args) => args.join(' ')).join('|')}`).join(' ');
      throw new Error(`${label} returned HTTP ${result.status}: ${result.body.toString('utf8')}; AUTH=${authCount}; logs=${peerLogs}${serverError ? `; ${serverError.message}` : ''}`);
    }
  };
  const waitFor = async (description, predicate, timeoutMs = 5000) => {
    const deadline = Date.now() + timeoutMs;
    while (Date.now() < deadline) {
      if (predicate()) return;
      if (app.child.exitCode !== null) throw new Error(`Redis Cluster pool server exited during ${description}`);
      await new Promise((resolve) => setTimeout(resolve, 10));
    }
    throw new Error(`Timed out waiting for ${description}`);
  };

  try {
    const file = 'D/Rd/Redis_cluster_pool.integration.goose';
    console.log(`Goose integration run: ${file}`);
    built = buildGooseProgram(file, 'gotro-redis-cluster-pool-');
    directory = built.directory;
    app = await startGoose();

    const moved = await app.request('/moved');
    assertStatus(moved, 200, 'Redis Cluster MOVED command');
    if (!moved.body.equals(bulk('moved-ok'))) throw new Error('Redis Cluster MOVED retry returned the wrong reply');
    const afterMoved = await app.request('/after-moved');
    assertStatus(afterMoved, 200, 'Redis Cluster cached MOVED route');
    if (!afterMoved.body.equals(bulk('moved-ok'))) throw new Error('Redis Cluster MOVED route was not cached');

    const ask = await app.request('/ask');
    assertStatus(ask, 200, 'Redis Cluster ASK command');
    if (!ask.body.equals(bulk('ask-ok'))) throw new Error('Redis Cluster ASK retry returned the wrong reply');
    const afterAsk = await app.request('/after-ask');
    assertStatus(afterAsk, 200, 'Redis Cluster ASK route');
    if (!afterAsk.body.equals(bulk('ask-ok'))) throw new Error('Redis Cluster ASK retry did not run');

    const ping = await app.request('/ping');
    assertStatus(ping, 200, 'keyless Redis Cluster command');
    if (!ping.body.equals(Buffer.from('+PONG\r\n'))) throw new Error('Keyless Redis Cluster command changed reply bytes');
    const multi = await app.request('/mget');
    assertStatus(multi, 200, 'same-slot multi-key Redis Cluster command');
    if (!multi.body.equals(array(bulk('left'), bulk('right')))) {
      throw new Error('Redis Cluster same-slot multi-key command returned the wrong reply');
    }
    const crossslot = await app.request('/crossslot');
    assertStatus(crossslot, 400, 'cross-slot Redis Cluster command');
    if (!crossslot.body.toString('utf8').includes('CROSSSLOT')) {
      throw new Error(`Redis Cluster cross-slot rejection was unclear: ${crossslot.body.toString('utf8')}`);
    }

    const delayA = app.request('/delay-a');
    const delayB = app.request('/delay-b');
    await waitFor('two simultaneous Cluster commands', () => activeCommands === 2);
    const delayC = app.request('/delay-c');
    const queueDeadline = Date.now() + 3000;
    let queued = false;
    while (!queued && Date.now() < queueDeadline) {
      const stats = await app.request('/stats');
      queued = stats.status === 200 && stats.body.toString('utf8') === '1';
      if (!queued) await new Promise((resolve) => setTimeout(resolve, 10));
    }
    if (!queued) throw new Error('Redis Cluster pool did not enqueue its third command');
    const overflow = await app.request('/overflow');
    assertStatus(overflow, 503, 'Redis Cluster waiter saturation');
    const delays = await Promise.all([delayA, delayB, delayC]);
    for (let index = 0; index < delays.length; index++) {
      assertStatus(delays[index], 200, `Redis Cluster delayed command ${index + 1}`);
      if (!delays[index].body.equals(bulk(`delay-${['a', 'b', 'c'][index]}`))) {
        throw new Error('Redis Cluster pool returned a mismatched delayed reply');
      }
    }

    await stopGoose();
    app = await startGoose('1');
    const timeoutConnections = peers.get('seed').connectionCount;
    const timedOut = await app.request('/timeout');
    assertStatus(timedOut, 504, 'Redis Cluster socket timeout');
    const connectionsAfterTimeout = peers.get('seed').connectionCount;
    if (connectionsAfterTimeout !== timeoutConnections + 1) {
      throw new Error(`Redis Cluster timeout did not open one command connection: seed connections ${timeoutConnections} -> ${connectionsAfterTimeout}`);
    }
    const recovered = await app.request('/recover');
    assertStatus(recovered, 200, 'Redis Cluster reconnect after timeout');
    if (!recovered.body.equals(bulk('recovered')) || peers.get('seed').connectionCount !== connectionsAfterTimeout + 1) {
      throw new Error(`Redis Cluster pool did not reconnect after timeout: seed connections ${connectionsAfterTimeout} -> ${peers.get('seed').connectionCount}, reply=${recovered.body.toString('utf8')}`);
    }

    const seedCommands = peers.get('seed').requests;
    const targetCommands = peers.get('target').requests;
    const movedAtSeed = seedCommands.filter((args) => args[0] === 'GET' && args[1] === 'pool:{moved}:value').length;
    const movedAtTarget = targetCommands.filter((args) => args[0] === 'GET' && args[1] === 'pool:{moved}:value').length;
    const askAtSeed = seedCommands.filter((args) => args[0] === 'GET' && args[1] === 'pool:{ask}:value').length;
    const pingCommands = seedCommands.filter((args) => args.length === 1 && args[0] === 'PING').length;
    const multiCommands = seedCommands.filter((args) => args[0] === 'MGET').length;
    const askingAtTarget = targetCommands.filter((args) => args[0] === 'ASKING').length;
    const askCommandCount = targetCommands.filter((args) => args[0] === 'GET' && args[1] === 'pool:{ask}:value').length;
    const connectionCount = [...peers.values()].reduce((sum, state) => sum + state.connectionCount, 0);
    const errors = [...peers.values()].filter((state) => state.error !== null);
    if (movedAtSeed !== 1 || movedAtTarget !== 2 || askAtSeed !== 2
      || askingAtTarget !== 2 || askCommandCount !== 2
      || pingCommands !== 1 || multiCommands !== 1
      || maximumActiveCommands !== 2 || authCount !== connectionCount
      || seedCommands.some((args) => args[0] === 'SELECT') || errors.length > 0 || serverError !== null) {
      throw new Error(`Redis Cluster pool checks differed: MOVED seed/target=${movedAtSeed}/${movedAtTarget}, ASK seed/target=${askAtSeed}/${askingAtTarget}/${askCommandCount}, concurrent=${maximumActiveCommands}, AUTH/connections=${authCount}/${connectionCount}, errors=${errors.map((state) => `${state.name}:${state.error.message}`).join(';')}${serverError ? `; ${serverError.message}` : ''}`);
    }
    await stopGoose();
  } finally {
    if (app && !app.stopped && app.child.exitCode === null && app.child.signalCode === null) {
      app.child.kill('SIGTERM');
      await Promise.race([app.closed, new Promise((resolve) => setTimeout(resolve, 2000))]);
    }
    for (const state of peers.values()) {
      for (const socket of state.sockets) socket.destroy();
    }
    await Promise.all([...peers.values()].map((state) => new Promise((resolve) => state.server.close(resolve))));
    if (directory) rmSync(directory, { recursive: true, force: true });
  }
}

async function runRqliteIntegration() {
  const username = 'tester';
  const password = 'p@ss';
  const basic = `Basic ${Buffer.from(`${username}:${password}`).toString('base64')}`;
  const expected = [
    {
      method: 'POST', url: '/db/execute', authorization: basic,
      body: '["CREATE TABLE songs(id INTEGER PRIMARY KEY, name TEXT)","INSERT INTO songs(name) VALUES(?)"]',
      status: 200,
      response: '{"results":[{"rows_affected":0},{"last_insert_id":7,"rows_affected":1}]}',
    },
    {
      method: 'POST', url: '/db/query', authorization: undefined,
      body: '[["SELECT id,name FROM songs WHERE id=?",7]]',
      status: 200,
      response: '{"results":[{"columns":["id","name"],"types":["integer","text"],"values":[[7,"Goose"]]}]}',
    },
    {
      method: 'POST', url: '/db/query', authorization: undefined,
      body: '["SELECT * FROM missing"]',
      status: 200,
      response: '{"results":[{"error":"no such table","error_v2":{"message":"no such table"}}]}',
    },
    {
      method: 'POST', url: '/db/execute', authorization: basic,
      body: '["SELECT 1"]',
      status: 401,
      response: '{"error":"unauthorized"}',
    },
  ];
  let requestCount = 0;
  let serverError = null;
  const server = httpServer.createServer((request, response) => {
    const chunks = [];
    request.on('data', (chunk) => chunks.push(chunk));
    request.on('end', () => {
      const actualBody = Buffer.concat(chunks).toString('utf8');
      const expectedRequest = expected[requestCount];
      const contentType = request.headers['content-type'] ?? '';
      if (expectedRequest === undefined
          || request.method !== expectedRequest.method
          || request.url !== expectedRequest.url
          || actualBody !== expectedRequest.body
          || request.headers.authorization !== expectedRequest.authorization
          || !contentType.startsWith('application/json')) {
        serverError = new Error(`Unexpected rqlite request ${requestCount + 1}: ${request.method} ${request.url}`);
        response.writeHead(500, { 'Content-Type': 'application/json' });
        response.end('{"error":"unexpected request"}');
        return;
      }
      requestCount++;
      response.writeHead(expectedRequest.status, { 'Content-Type': 'application/json' });
      response.end(expectedRequest.response);
    });
  });
  await new Promise((resolve, reject) => {
    server.once('error', reject);
    server.listen(0, '127.0.0.1', resolve);
  });
  const port = server.address().port;
  const file = 'D/Rq/Rqlite_integration.goose';
  console.log(`Goose integration run: ${file}`);
  let status = 1;
  try {
    const child = spawn(goose, ['run', file], {
      cwd: root,
      env: { ...process.env, GOTRO_RQLITE_TEST_PORT: String(port) },
      stdio: 'inherit',
    });
    status = await new Promise((resolve, reject) => {
      child.once('error', reject);
      child.once('close', (code) => resolve(code ?? 1));
    });
  } finally {
    await new Promise((resolve) => server.close(resolve));
  }
  if (status !== 0 || requestCount !== expected.length || serverError !== null) {
    if (requestCount !== expected.length) console.error(`Expected ${expected.length} rqlite HTTP requests, got ${requestCount}`);
    if (serverError !== null) console.error(`Unexpected rqlite peer request: ${serverError.message}`);
    process.exitCode = status || 1;
  }
}

async function runClickHouseIntegration() {
  let queryCount = 0;
  let nativePoolQueryCount = 0;
  const nativePoolSockets = new Set();
  const nativePoolQueriesPerSocket = new Map();
  const nativePoolClosedSockets = new Set();
  const socketIds = new WeakMap();
  let nextSocketId = 1;
  let serverError = null;
  const sockets = new Set();
  let hostnameMismatchConnections = 0;
  let hostnameMismatchAccepted = false;
  const serverHello = Buffer.from([
    0, 21, ...Buffer.from('clickhouse-goose-test'),
    24, 8, 0xBC, 0xA9, 3,
    3, ...Buffer.from('UTC'),
    4, ...Buffer.from('test'),
    1,
  ]);
  const timezoneServerHello = Buffer.from([
    0, 21, ...Buffer.from('clickhouse-goose-test'),
    24, 8, 0xBC, 0xA9, 3, 12, ...Buffer.from('Asia/Jakarta'),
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
  const nativeQueryRequest = (query, compression = false) => Buffer.from([
    ...varUInt(1), ...chString(''), 1,
    ...chString(''), ...chString(''), ...chString(''), ...Array(8).fill(0),
    1, ...chString(''), ...chString(''), ...chString('gotro-goose'),
    ...varUInt(1), ...varUInt(0), ...varUInt(54460),
    ...chString(''), ...varUInt(0), ...varUInt(0), 0,
    ...varUInt(0), ...varUInt(0), ...varUInt(0),
    ...chString(''), ...chString(''),
    2, compression ? 1 : 0, ...chString(query), ...chString(''),
  ]);
  const int32LE = (value) => { const bytes = Buffer.alloc(4); bytes.writeInt32LE(value); return [...bytes]; };
  const int64LE = (value) => { const bytes = Buffer.alloc(8); bytes.writeBigInt64LE(BigInt(value)); return [...bytes]; };
  const signedLE = (value, width) => {
    let encoded = BigInt(value);
    if (encoded < 0n) encoded += 1n << BigInt(width * 8);
    const bytes = [];
    for (let index = 0; index < width; index++) {
      bytes.push(Number(encoded & 0xFFn));
      encoded >>= 8n;
    }
    return bytes;
  };
  const uint16LE = (value) => { const bytes = Buffer.alloc(2); bytes.writeUInt16LE(value); return [...bytes]; };
  const uint32LE = (value) => { const bytes = Buffer.alloc(4); bytes.writeUInt32LE(value); return [...bytes]; };
  const uint64LE = (value) => { const bytes = Buffer.alloc(8); bytes.writeBigUInt64LE(BigInt(value)); return [...bytes]; };
  const float32LE = (value) => { const bytes = Buffer.alloc(4); bytes.writeFloatLE(value); return [...bytes]; };
  const float64LE = (value) => { const bytes = Buffer.alloc(8); bytes.writeDoubleLE(value); return [...bytes]; };
  const uuidA = '00112233-4455-6677-8899-aabbccddeeff';
  const uuidB = 'ffeeddcc-bbaa-9988-7766-554433221100';
  const zeroUUID = '00000000-0000-0000-0000-000000000000';
  const uuidWire = (value) => {
    const canonical = Buffer.from(value.replace(/-/g, ''), 'hex');
    if (canonical.length !== 16) throw new Error(`Invalid UUID fixture: ${value}`);
    return [...canonical.subarray(0, 8)].reverse().concat([...canonical.subarray(8, 16)].reverse());
  };
  const ipv4Wire = (value) => value.split('.').map(Number).reverse();
  const ipv6Wire = (value) => value.split(':').flatMap((group) => {
    const padded = group.padStart(4, '0');
    return [Number.parseInt(padded.slice(0, 2), 16), Number.parseInt(padded.slice(2), 16)];
  });
  const arrayOffsets = (rows) => {
    let total = 0;
    return rows.flatMap((row) => { total += row.length; return uint64LE(total); });
  };
  const offsetsFromCounts = (counts) => {
    let total = 0;
    return counts.flatMap((count) => { total += count; return uint64LE(total); });
  };
  const nestedArrayOffsets = (rows) => [
    ...offsetsFromCounts(rows.map((nested) => nested.length)),
    ...arrayOffsets(rows.flat()),
  ];
  const tripleNestedArrayOffsets = (rows) => [
    ...offsetsFromCounts(rows.map((outer) => outer.length)),
    ...offsetsFromCounts(rows.flat().map((middle) => middle.length)),
    ...arrayOffsets(rows.flat(2)),
  ];
  const quadrupleNestedArrayOffsets = (rows) => [
    ...offsetsFromCounts(rows.map((outer) => outer.length)),
    ...offsetsFromCounts(rows.flat().map((second) => second.length)),
    ...offsetsFromCounts(rows.flat(2).map((third) => third.length)),
    ...arrayOffsets(rows.flat(3)),
  ];
  const nestedArrayOffsetsAtDepth = (rows, depth) => {
    let arrays = rows;
    const offsets = [];
    for (let level = 0; level < depth; level++) {
      offsets.push(...arrayOffsets(arrays));
      arrays = arrays.flat();
    }
    return offsets;
  };
  const nestedArrayTupleFieldValues = (ids) => ids.map((id) => Number(id) === 42 ? [[-2, [3, 4]], [5, []]] : []);
  const deepArrayTupleValues = (ids) => ids.map((id) => Number(id) === 42
    ? [[31, ['chapter', [41, 'deep-a']]], [32, ['verse', [42, 'deep-b']]]]
    : []);
  const nestedArrayTupleMapTupleValues = (ids) => ids.map((id) => Number(id) === 42 ? [
    [41, [['first', ['one', 10]], ['second', ['two', 20]]]],
    [42, [['third', ['three', 30]]]],
  ] : []);
  const nestedArrayTupleValues = (ids) => ids.map((id) => Number(id) === 42 ? [
    [21, ['intro', [['lang', 'en'], ['missing', null]]]],
    [22, ['verse', [['lang', 'id']]]],
  ] : []);
  const arrayMapValues = (ids) => ids.map((id) => Number(id) === 42 ? [
    [['first', 'alpha'], ['missing', null]],
    [],
  ] : []);
  const arrayMapArrayValues = (ids) => ids.map((id) => Number(id) === 42 ? [
    [['empty', []], ['scores', [2, 3]]],
    [],
  ] : []);
  const arrayMapTupleValues = (ids) => ids.map((id) => Number(id) === 42 ? [
    [['first', ['one', 10]], ['second', ['two', 20]]],
    [],
  ] : []);
  const arrayMapNestedValues = (ids) => ids.map((id) => Number(id) === 42 ? [
    [['empty', []], ['inner', [[-2, null], [1, 'one']]]],
    [],
  ] : []);
  const arrayMapTupleArraysValues = (ids) => ids.map((id) => Number(id) === 42 ? [
    [['scores', [[1, 'alpha'], [2, null]]], ['empty', []]],
    [],
  ] : []);
  const nestedArrayTupleFieldMapValues = (ids) => ids.map((id) => Number(id) === 42 ? [
    [11, [['first', [['caption', 'alpha'], ['missing', null]]], ['empty', []]]],
    [12, [['only', [['caption', 'beta']]]]],
  ] : []);
  const nestedArrayTupleMapValues = (ids) => ids.map((id) => Number(id) === 42 ? [['east', [6, 7]], ['empty', []]] : []);
  const nestedTupleMapFieldValues = (ids) => ids.flatMap((id) => Number(id) === 42 ? [[
    ['inner', [['branch', [['leaf', [[1, 'one'], [-2, null]]]]]]], ['empty', []],
  ], [], []] : []);
  const nestedTupleMapMiddleValues = (ids) => nestedTupleMapFieldValues(ids)
    .flatMap((entries) => entries.map(([, values]) => values));
  const nestedTupleMapDeepValues = (ids) => nestedTupleMapMiddleValues(ids)
    .flatMap((entries) => entries.map(([, values]) => values));
  const nestedTupleMapLeafValues = (ids) => nestedTupleMapDeepValues(ids)
    .flatMap((entries) => entries.flatMap(([, values]) => values));
  const deepArrayDepth = 128;
  const deepArrayDepthType = `${'Array('.repeat(deepArrayDepth)}Int32${')'.repeat(deepArrayDepth)}`;
  const deepArrayDepthValues = (ids) => ids.map((id) => {
    if (Number(id) !== 42) return [];
    let value = 17;
    for (let depth = 0; depth < deepArrayDepth; depth++) value = [value];
    return value;
  });
  const dataBlock = (ids, names, deltas, wide, active, rates, fixed, dates, dates32, times, times64, nullableFlags, nullableValues, amount32, amount64, decimalFlags, decimalValues, amount128, amount256, nullable128Flags, nullable128Values, nullableDateFlags, nullableDates, int32Arrays, stringArrays, uint64Arrays, boolArrays, fixedStringArrays, intMaps, nullableStringMaps, float32Arrays, nullableFloat64Arrays, float32Maps, nullableFloat64Maps, decimal32Arrays, nullableDecimal256Maps, integerStringMaps, unsignedStringMaps, nestedArrays = ids.map(() => []), dateArrays = ids.map(() => []), nullableDate32Arrays = ids.map(() => []), utcDateTimeArrays = ids.map(() => []), nullableUtcDateTime64Arrays = ids.map(() => []), deepNestedArrays = ids.map(() => []), uuidValues = ids.map((id) => Number(id) === 42 ? uuidA : uuidB), uuidArrays = ids.map((id) => Number(id) === 42 ? [uuidA, null, uuidB] : []), uuidMaps = ids.map((id) => Number(id) === 42 ? [[uuidA, uuidB], [uuidB, null]] : []), fourDeepNestedArrays = ids.map((id) => Number(id) === 42 ? [[[[1, null], []], [[-3, 4]]], [[[5]]]] : []), fiveDeepNestedArrays = ids.map((id) => Number(id) === 42 ? [[[[[1, null], []]], [[[-3, 4]]]], [[[[5]]]]] : []), arrayValueMaps = ids.map((id) => Number(id) === 42 ? [['numbers', [1, null]], ['empty', []], ['nil', null], ['tail', [-3, 4]]] : []), tupleValueMaps = ids.map((id) => Number(id) === 42 ? [['first', [-7, null, [[9]]]], ['nil', null], ['last', [4, 'four', [[5]]]]] : []), nestedMapValueMaps = ids.map((id) => Number(id) === 42 ? [['inner', [[1, 'one'], [-2, null]]], ['empty', []]] : []), nestedComplexTupleMaps = ids.map((id) => Number(id) === 42 ? [['one', 1], ['nil', null]] : []), ipv4Arrays = ids.map((id) => Number(id) === 42 ? ['192.0.2.1', '198.51.100.7'] : []), ipv6Arrays = ids.map((id) => Number(id) === 42 ? ['2001:0db8:0000:0000:0000:0000:0000:0001'] : []), ipv4Maps = ids.map((id) => Number(id) === 42 ? [['loopback-test', '127.0.0.1']] : []), ipv6Maps = ids.map((id) => Number(id) === 42 ? [['documentation', '2001:0db8:0000:0000:0000:0000:0000:0002']] : [])) => [
    1, // Data packet
    0, // empty table name
    1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0, // block info
    70, ids.length,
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
    ...chString('fixed'), ...chString('FixedString(4)'), 0,
    ...fixed.flat(),
    ...chString('date'), ...chString('Date'), 0,
    ...dates.flatMap(uint16LE),
    ...chString('date32'), ...chString('Date32'), 0,
    ...dates32.flatMap(int32LE),
    ...chString('time'), ...chString("DateTime('UTC')"), 0,
    ...times.flatMap(uint32LE),
    ...chString('time64'), ...chString("DateTime64(3, 'UTC')"), 0,
    ...times64.flatMap(int64LE),
    ...chString('maybe'), ...chString('Nullable(Int32)'), 0,
    ...nullableFlags,
    ...nullableValues.flatMap(int32LE),
    ...chString('amount32'), ...chString('Decimal32(2)'), 0,
    ...amount32.flatMap(int32LE),
    ...chString('amount64'), ...chString('Decimal(18, 4)'), 0,
    ...amount64.flatMap(int64LE),
    ...chString('maybe_amount64'), ...chString('Nullable(Decimal64(4))'), 0,
    ...decimalFlags,
    ...decimalValues.flatMap(int64LE),
    ...chString('amount128'), ...chString('Decimal128(4)'), 0,
    ...amount128.flatMap((value) => signedLE(value, 16)),
    ...chString('amount256'), ...chString('Decimal256(6)'), 0,
    ...amount256.flatMap((value) => signedLE(value, 32)),
    ...chString('maybe_amount128'), ...chString('Nullable(Decimal128(4))'), 0,
    ...nullable128Flags,
    ...nullable128Values.flatMap((value) => signedLE(value, 16)),
    ...chString('maybe_date'), ...chString('Nullable(Date)'), 0,
    ...nullableDateFlags,
    ...nullableDates.flatMap(uint16LE),
    ...chString('numbers_with_nulls'), ...chString('Array(Nullable(Int32))'), 0,
    ...arrayOffsets(int32Arrays),
    ...int32Arrays.flatMap((values) => values.map((value) => value === null ? 1 : 0)),
    ...int32Arrays.flatMap((values) => values.flatMap((value) => int32LE(value ?? 0))),
    ...chString('labels'), ...chString('Array(String)'), 0,
    ...arrayOffsets(stringArrays),
    ...stringArrays.flatMap((values) => values.flatMap(chString)),
    ...chString('wide_numbers'), ...chString('Array(UInt64)'), 0,
    ...arrayOffsets(uint64Arrays),
    ...uint64Arrays.flatMap((values) => values.flatMap(uint64LE)),
    ...chString('flags'), ...chString('Array(Bool)'), 0,
    ...arrayOffsets(boolArrays),
    ...boolArrays.flatMap((values) => values.map((value) => value ? 1 : 0)),
    ...chString('fixed_labels'), ...chString('Array(FixedString(4))'), 0,
    ...arrayOffsets(fixedStringArrays),
    ...fixedStringArrays.flatMap((values) => values.flatMap((value) => [...Buffer.from(value)])),
    ...chString('integer_labels'), ...chString('Map(String, Int32)'), 0,
    ...arrayOffsets(intMaps),
    ...intMaps.flatMap((values) => values.flatMap(([key]) => chString(key))),
    ...intMaps.flatMap((values) => values.flatMap(([, value]) => int32LE(value))),
    ...chString('optional_labels'), ...chString('Map(String, Nullable(String))'), 0,
    ...arrayOffsets(nullableStringMaps),
    ...nullableStringMaps.flatMap((values) => values.flatMap(([key]) => chString(key))),
    ...nullableStringMaps.flatMap((values) => values.map(([, value]) => value === null ? 1 : 0)),
    ...nullableStringMaps.flatMap((values) => values.flatMap(([, value]) => chString(value ?? ''))),
    ...chString('float32_values'), ...chString('Array(Float32)'), 0,
    ...arrayOffsets(float32Arrays),
    ...float32Arrays.flatMap((values) => values.flatMap(float32LE)),
    ...chString('optional_float64_values'), ...chString('Array(Nullable(Float64))'), 0,
    ...arrayOffsets(nullableFloat64Arrays),
    ...nullableFloat64Arrays.flatMap((values) => values.map((value) => value === null ? 1 : 0)),
    ...nullableFloat64Arrays.flatMap((values) => values.flatMap((value) => float64LE(value ?? 0))),
    ...chString('float32_by_key'), ...chString('Map(String, Float32)'), 0,
    ...arrayOffsets(float32Maps),
    ...float32Maps.flatMap((values) => values.flatMap(([key]) => chString(key))),
    ...float32Maps.flatMap((values) => values.flatMap(([, value]) => float32LE(value))),
    ...chString('optional_float64_by_key'), ...chString('Map(String, Nullable(Float64))'), 0,
    ...arrayOffsets(nullableFloat64Maps),
    ...nullableFloat64Maps.flatMap((values) => values.flatMap(([key]) => chString(key))),
    ...nullableFloat64Maps.flatMap((values) => values.map(([, value]) => value === null ? 1 : 0)),
    ...nullableFloat64Maps.flatMap((values) => values.flatMap(([, value]) => float64LE(value ?? 0))),
    ...chString('decimal_amounts'), ...chString('Array(Decimal32(2))'), 0,
    ...arrayOffsets(decimal32Arrays),
    ...decimal32Arrays.flatMap((values) => values.flatMap(int32LE)),
    ...chString('optional_huge_amounts'), ...chString('Map(String, Nullable(Decimal256(6)))'), 0,
    ...arrayOffsets(nullableDecimal256Maps),
    ...nullableDecimal256Maps.flatMap((values) => values.flatMap(([key]) => chString(key))),
    ...nullableDecimal256Maps.flatMap((values) => values.map(([, value]) => value === null ? 1 : 0)),
    ...nullableDecimal256Maps.flatMap((values) => values.flatMap(([, value]) => signedLE(value ?? 0, 32))),
    ...chString('integer_key_labels'), ...chString('Map(Int64, String)'), 0,
    ...arrayOffsets(integerStringMaps),
    ...integerStringMaps.flatMap((values) => values.flatMap(([key]) => int64LE(key))),
    ...integerStringMaps.flatMap((values) => values.flatMap(([, value]) => chString(value))),
    ...chString('unsigned_key_labels'), ...chString('Map(UInt64, String)'), 0,
    ...arrayOffsets(unsignedStringMaps),
    ...unsignedStringMaps.flatMap((values) => values.flatMap(([key]) => uint64LE(key))),
    ...unsignedStringMaps.flatMap((values) => values.flatMap(([, value]) => chString(value))),
    ...chString('nested_numbers'), ...chString('Array(Array(Nullable(Int32)))'), 0,
    ...nestedArrayOffsets(nestedArrays),
    ...nestedArrays.flat(2).map((value) => value === null ? 1 : 0),
    ...nestedArrays.flat(2).flatMap((value) => int32LE(value ?? 0)),
    ...chString('dates'), ...chString('Array(Date)'), 0,
    ...arrayOffsets(dateArrays),
    ...dateArrays.flatMap((values) => values.flatMap(uint16LE)),
    ...chString('nullable_dates32'), ...chString('Array(Nullable(Date32))'), 0,
    ...arrayOffsets(nullableDate32Arrays),
    ...nullableDate32Arrays.flatMap((values) => values.map((value) => value === null ? 1 : 0)),
    ...nullableDate32Arrays.flatMap((values) => values.flatMap((value) => int32LE(value ?? 0))),
    ...chString('utc_times'), ...chString('Array(DateTime)'), 0,
    ...arrayOffsets(utcDateTimeArrays),
    ...utcDateTimeArrays.flatMap((values) => values.flatMap(uint32LE)),
    ...chString('nullable_utc_times64'), ...chString('Array(Nullable(DateTime64(3)))'), 0,
    ...arrayOffsets(nullableUtcDateTime64Arrays),
    ...nullableUtcDateTime64Arrays.flatMap((values) => values.map((value) => value === null ? 1 : 0)),
    ...nullableUtcDateTime64Arrays.flatMap((values) => values.flatMap((value) => int64LE(value ?? 0))),
    ...chString('deep_nested_numbers'), ...chString('Array(Array(Array(Nullable(Int32))))'), 0,
    ...tripleNestedArrayOffsets(deepNestedArrays),
    ...deepNestedArrays.flat(3).map((value) => value === null ? 1 : 0),
    ...deepNestedArrays.flat(3).flatMap((value) => int32LE(value ?? 0)),
    ...chString('four_deep_nested_numbers'), ...chString('Array(Array(Array(Array(Nullable(Int32)))))'), 0,
    ...quadrupleNestedArrayOffsets(fourDeepNestedArrays),
    ...fourDeepNestedArrays.flat(4).map((value) => value === null ? 1 : 0),
    ...fourDeepNestedArrays.flat(4).flatMap((value) => int32LE(value ?? 0)),
    ...chString('five_deep_nested_numbers'), ...chString('Array(Array(Array(Array(Array(Nullable(Int32))))))'), 0,
    ...nestedArrayOffsetsAtDepth(fiveDeepNestedArrays, 5),
    ...fiveDeepNestedArrays.flat(5).map((value) => value === null ? 1 : 0),
    ...fiveDeepNestedArrays.flat(5).flatMap((value) => int32LE(value ?? 0)),
    ...chString('uuid_value'), ...chString('UUID'), 0,
    ...uuidValues.flatMap(uuidWire),
    ...chString('nullable_uuids'), ...chString('Array(Nullable(UUID))'), 0,
    ...arrayOffsets(uuidArrays),
    ...uuidArrays.flatMap((values) => values.map((value) => value === null ? 1 : 0)),
    ...uuidArrays.flatMap((values) => values.flatMap((value) => uuidWire(value ?? zeroUUID))),
    ...chString('uuid_map'), ...chString('Map(UUID, Nullable(UUID))'), 0,
    ...arrayOffsets(uuidMaps),
    ...uuidMaps.flatMap((values) => values.flatMap(([key]) => uuidWire(key))),
    ...uuidMaps.flatMap((values) => values.map(([, value]) => value === null ? 1 : 0)),
    ...uuidMaps.flatMap((values) => values.flatMap(([, value]) => uuidWire(value ?? zeroUUID))),
    ...chString('tuple_value'), ...chString('Tuple(Int32, String)'), 0,
    ...ids.flatMap((id) => int32LE(Number(id) === 42 ? -7 : 1)),
    ...ids.flatMap((id) => chString(Number(id) === 42 ? 'first' : 'second')),
    ...chString('named_tuple_value'), ...chString('Tuple(`delta-id` Int32, label String)'), 0,
    ...ids.flatMap((id) => int32LE(Number(id) === 42 ? -7 : 1)),
    ...ids.flatMap((id) => chString(Number(id) === 42 ? 'first' : 'second')),
    ...chString('nullable_tuple_value'), ...chString('Tuple(Int32, Nullable(String))'), 0,
    ...ids.flatMap((id) => int32LE(Number(id) === 42 ? -7 : 1)),
    ...ids.map((id) => Number(id) === 42 ? 1 : 0),
    ...ids.flatMap((id) => chString(Number(id) === 42 ? '' : 'present')),
    ...chString('date_mapping'), ...chString('Map(String, Date)'), 0,
    ...arrayOffsets([Number(ids[0]) === 42 ? ['epoch', 'next'] : []]),
    ...(Number(ids[0]) === 42 ? ['epoch', 'next'] : []).flatMap(chString),
    ...(Number(ids[0]) === 42 ? [20000, 20001] : []).flatMap(uint16LE),
    ...chString('nullable_date32_mapping'), ...chString('Map(String, Nullable(Date32))'), 0,
    ...arrayOffsets([Number(ids[0]) === 42 ? ['epoch', 'missing'] : ['tomorrow']]),
    ...(Number(ids[0]) === 42 ? ['epoch', 'missing'] : ['tomorrow']).flatMap(chString),
    ...(Number(ids[0]) === 42 ? [0, 1] : [0]),
    ...(Number(ids[0]) === 42 ? [-1, 0] : [1]).flatMap(int32LE),
    ...chString('utc_time_mapping'), ...chString("Map(String, Nullable(DateTime64(3, 'UTC')))"), 0,
    ...arrayOffsets([Number(ids[0]) === 42 ? ['epoch', 'missing'] : []]),
    ...(Number(ids[0]) === 42 ? ['epoch', 'missing'] : []).flatMap(chString),
    ...(Number(ids[0]) === 42 ? [0, 1] : []),
    ...(Number(ids[0]) === 42 ? [0, 0] : []).flatMap(int64LE),
    ...chString('array_values_by_key'), ...chString('Map(String, Nullable(Array(Nullable(Int32))))'), 0,
    ...arrayOffsets(arrayValueMaps),
    ...arrayValueMaps.flatMap((values) => values.flatMap(([key]) => chString(key))),
    ...arrayValueMaps.flatMap((values) => values.map(([, items]) => items === null ? 1 : 0)),
    ...arrayOffsets(arrayValueMaps.flatMap((values) => values.map(([, items]) => items ?? []))),
    ...arrayValueMaps.flatMap((values) => values.flatMap(([, items]) => (items ?? []).map((value) => value === null ? 1 : 0))),
    ...arrayValueMaps.flatMap((values) => values.flatMap(([, items]) => (items ?? []).flatMap((value) => int32LE(value ?? 0)))),
    ...chString('tuple_values_by_key'), ...chString('Map(String, Nullable(Tuple(Int32, Nullable(String), Tuple(Tuple(UInt8)))))'), 0,
    ...arrayOffsets(tupleValueMaps),
    ...tupleValueMaps.flatMap((values) => values.flatMap(([key]) => chString(key))),
    ...tupleValueMaps.flatMap((values) => values.map(([, tuple]) => tuple === null ? 1 : 0)),
    ...tupleValueMaps.flatMap((values) => values.flatMap(([, tuple]) => int32LE(tuple?.[0] ?? 0))),
    ...tupleValueMaps.flatMap((values) => values.map(([, tuple]) => tuple === null || tuple[1] === null ? 1 : 0)),
    ...tupleValueMaps.flatMap((values) => values.flatMap(([, tuple]) => chString(tuple?.[1] ?? ''))),
    ...tupleValueMaps.flatMap((values) => values.flatMap(([, tuple]) => tuple?.[2]?.[0]?.[0] ?? 0)),
    ...chString('nested_map_values_by_key'), ...chString('Map(String, Map(Int32, Nullable(String)))'), 0,
    ...arrayOffsets(nestedMapValueMaps),
    ...nestedMapValueMaps.flatMap((values) => values.flatMap(([key]) => chString(key))),
    ...arrayOffsets(nestedMapValueMaps.flatMap((values) => values.map(([, map]) => map))),
    ...nestedMapValueMaps.flatMap((values) => values.flatMap(([, map]) => map.flatMap(([key]) => int32LE(key)))),
    ...nestedMapValueMaps.flatMap((values) => values.flatMap(([, map]) => map.map(([, value]) => value === null ? 1 : 0))),
    ...nestedMapValueMaps.flatMap((values) => values.flatMap(([, map]) => map.flatMap(([, value]) => chString(value ?? '')))),
    ...chString('tuple_array_values_by_key'), ...chString('Map(String, Tuple(Int32, Nullable(Array(Int32))))'), 0,
    ...arrayOffsets(ids.map((id) => Number(id) === 42 ? ['numbers', 'empty', 'nil'] : [])),
    ...ids.flatMap((id) => Number(id) === 42 ? [...chString('numbers'), ...chString('empty'), ...chString('nil')] : []),
    ...ids.flatMap((id) => Number(id) === 42 ? [...int32LE(7), ...int32LE(9), ...int32LE(11)] : []),
    ...ids.flatMap((id) => Number(id) === 42 ? [0, 0, 1] : []),
    ...arrayOffsets(ids.flatMap((id) => Number(id) === 42 ? [[1, -2], [], []] : [])),
    ...ids.flatMap((id) => Number(id) === 42 ? [...int32LE(1), ...int32LE(-2)] : []),
    ...chString('nested_components'),
    ...chString('Tuple(id Int32, nested Tuple(label String, score Int8, deeper Tuple(root Tuple(leaf Nullable(UInt8)))), flags Map(String, Nullable(UInt8)))'), 0,
    ...ids.flatMap((id) => int32LE(Number(id) === 42 ? -3 : 7)),
    ...ids.flatMap((id) => chString(Number(id) === 42 ? 'inner' : 'last')),
    ...ids.flatMap((id) => signedLE(Number(id) === 42 ? 9 : -2, 1)),
    ...ids.map((id) => Number(id) === 42 ? 0 : 1),
    ...ids.map((id) => Number(id) === 42 ? 3 : 0),
    ...arrayOffsets(nestedComplexTupleMaps),
    ...nestedComplexTupleMaps.flatMap((values) => values.flatMap(([key]) => chString(key))),
    ...nestedComplexTupleMaps.flatMap((values) => values.map(([, value]) => value === null ? 1 : 0)),
    ...nestedComplexTupleMaps.flatMap((values) => values.map(([, value]) => value ?? 0)),
    ...chString('ipv4_values'), ...chString('Array(IPv4)'), 0,
    ...arrayOffsets(ipv4Arrays),
    ...ipv4Arrays.flatMap((values) => values.flatMap(ipv4Wire)),
    ...chString('ipv6_values'), ...chString('Array(IPv6)'), 0,
    ...arrayOffsets(ipv6Arrays),
    ...ipv6Arrays.flatMap((values) => values.flatMap(ipv6Wire)),
    ...chString('ipv4_by_key'), ...chString('Map(String, IPv4)'), 0,
    ...arrayOffsets(ipv4Maps),
    ...ipv4Maps.flatMap((values) => values.flatMap(([key]) => chString(key))),
    ...ipv4Maps.flatMap((values) => values.flatMap(([, value]) => ipv4Wire(value))),
    ...chString('ipv6_by_key'), ...chString('Map(String, IPv6)'), 0,
    ...arrayOffsets(ipv6Maps),
    ...ipv6Maps.flatMap((values) => values.flatMap(([key]) => chString(key))),
    ...ipv6Maps.flatMap((values) => values.flatMap(([, value]) => ipv6Wire(value))),
    ...chString('nested_array_tuple_field'), ...chString('Tuple(samples Array(Tuple(Int32, Array(Int32))), groups Map(String, Array(Int32)), records Map(String, Nullable(Tuple(label String, count Nullable(Int32), samples Array(Int32), metadata Map(String, Nullable(Int32)), samples_by_key Map(String, Array(Int32)), nested_by_key Map(String, Map(String, Map(String, Map(Int32, Nullable(String)))))))), array_tuple_map Array(Tuple(id Int32, labels Map(String, Map(String, Nullable(String))))), array_nested_tuple Array(Tuple(id Int32, metadata Tuple(label String, tags Map(String, Nullable(String))))), array_deep_tuple Array(Tuple(id Int32, metadata Tuple(label String, details Tuple(score Int32, marker String)))), array_tuple_map_tuple Array(Tuple(id Int32, labels Map(String, Tuple(caption String, score Int32)))), array_map Array(Map(String, Nullable(String))), array_map_arrays Array(Map(String, Array(Int32))))'), 0,
    ...arrayOffsets(nestedArrayTupleFieldValues(ids)),
    ...nestedArrayTupleFieldValues(ids).flatMap((tuples) => tuples.flatMap(([value]) => int32LE(value))),
    ...arrayOffsets(nestedArrayTupleFieldValues(ids).flatMap((tuples) => tuples.map(([, values]) => values))),
    ...nestedArrayTupleFieldValues(ids).flatMap((tuples) => tuples.flatMap(([, values]) => values.flatMap(int32LE))),
    ...arrayOffsets(nestedArrayTupleMapValues(ids)),
    ...nestedArrayTupleMapValues(ids).flatMap((entries) => entries.flatMap(([key]) => chString(key))),
    ...arrayOffsets(nestedArrayTupleMapValues(ids).flatMap((entries) => entries.map(([, values]) => values))),
    ...nestedArrayTupleMapValues(ids).flatMap((entries) => entries.flatMap(([, values]) => values.flatMap(int32LE))),
    ...arrayOffsets(ids.map((id) => Number(id) === 42 ? ['primary', 'secondary', 'missing'] : [])),
    ...ids.flatMap((id) => Number(id) === 42 ? [...chString('primary'), ...chString('secondary'), ...chString('missing')] : []),
    ...ids.flatMap((id) => Number(id) === 42 ? [0, 0, 1] : []),
    ...ids.flatMap((id) => Number(id) === 42 ? [...chString('one'), ...chString('two'), ...chString('')] : []),
    ...ids.flatMap((id) => Number(id) === 42 ? [0, 1, 0] : []),
    ...ids.flatMap((id) => Number(id) === 42 ? [...int32LE(7), ...int32LE(0), ...int32LE(0)] : []),
    ...arrayOffsets(ids.map((id) => Number(id) === 42 ? [[8, 9], [], []] : []).flat()),
    ...ids.flatMap((id) => Number(id) === 42 ? [...int32LE(8), ...int32LE(9)] : []),
    ...arrayOffsets(ids.flatMap((id) => Number(id) === 42 ? [['source', 'revision'], [], []] : [])),
    ...ids.flatMap((id) => Number(id) === 42 ? [...chString('source'), ...chString('revision')] : []),
    ...ids.flatMap((id) => Number(id) === 42 ? [0, 1] : []),
    ...ids.flatMap((id) => Number(id) === 42 ? [...int32LE(1), ...int32LE(0)] : []),
    ...arrayOffsets(ids.flatMap((id) => Number(id) === 42 ? [['main', 'quiet'], [], []] : [])),
    ...ids.flatMap((id) => Number(id) === 42 ? [...chString('main'), ...chString('quiet')] : []),
    ...arrayOffsets(ids.flatMap((id) => Number(id) === 42 ? [[[3, 4], []], [], []] : []).flat()),
    ...ids.flatMap((id) => Number(id) === 42 ? [...int32LE(3), ...int32LE(4)] : []),
    ...arrayOffsets(nestedTupleMapFieldValues(ids)),
    ...nestedTupleMapFieldValues(ids).flatMap((entries) => entries.flatMap(([key]) => chString(key))),
    ...arrayOffsets(nestedTupleMapFieldValues(ids).flatMap((entries) => entries.map(([, values]) => values))),
    ...nestedTupleMapMiddleValues(ids).flatMap((entries) => entries.flatMap(([key]) => chString(key))),
    ...arrayOffsets(nestedTupleMapMiddleValues(ids).flatMap((entries) => entries.map(([, values]) => values))),
    ...nestedTupleMapDeepValues(ids).flatMap((entries) => entries.flatMap(([key]) => chString(key))),
    ...arrayOffsets(nestedTupleMapDeepValues(ids).flatMap((entries) => entries.map(([, values]) => values))),
    ...nestedTupleMapLeafValues(ids).flatMap(([key]) => int32LE(key)),
    ...nestedTupleMapLeafValues(ids).map(([, value]) => value === null ? 1 : 0),
    ...nestedTupleMapLeafValues(ids).flatMap(([, value]) => chString(value ?? '')),
    ...arrayOffsets(nestedArrayTupleFieldMapValues(ids)),
    ...nestedArrayTupleFieldMapValues(ids).flatMap((tuples) => tuples.flatMap(([id]) => int32LE(id))),
    ...arrayOffsets(nestedArrayTupleFieldMapValues(ids).flatMap((tuples) => tuples.map(([, labels]) => labels))),
    ...nestedArrayTupleFieldMapValues(ids).flatMap((tuples) => tuples.flatMap(([, labels]) => labels.flatMap(([key]) => chString(key)))),
    ...arrayOffsets(nestedArrayTupleFieldMapValues(ids).flatMap((tuples) => tuples.flatMap(([, labels]) => labels.map(([, values]) => values)))),
    ...nestedArrayTupleFieldMapValues(ids).flatMap((tuples) => tuples.flatMap(([, labels]) => labels.flatMap(([, values]) => values.flatMap(([key]) => chString(key))))),
    ...nestedArrayTupleFieldMapValues(ids).flatMap((tuples) => tuples.flatMap(([, labels]) => labels.flatMap(([, values]) => values.map(([, value]) => value === null ? 1 : 0)))),
    ...nestedArrayTupleFieldMapValues(ids).flatMap((tuples) => tuples.flatMap(([, labels]) => labels.flatMap(([, values]) => values.flatMap(([, value]) => chString(value ?? ''))))),
    ...arrayOffsets(nestedArrayTupleValues(ids)),
    ...nestedArrayTupleValues(ids).flatMap((tuples) => tuples.flatMap(([id]) => int32LE(id))),
    ...nestedArrayTupleValues(ids).flatMap((tuples) => tuples.flatMap(([, metadata]) => chString(metadata[0]))),
    ...arrayOffsets(nestedArrayTupleValues(ids).flatMap((tuples) => tuples.map(([, metadata]) => metadata[1]))),
    ...nestedArrayTupleValues(ids).flatMap((tuples) => tuples.flatMap(([, metadata]) => metadata[1].flatMap(([key]) => chString(key)))),
    ...nestedArrayTupleValues(ids).flatMap((tuples) => tuples.flatMap(([, metadata]) => metadata[1].map(([, value]) => value === null ? 1 : 0))),
    ...nestedArrayTupleValues(ids).flatMap((tuples) => tuples.flatMap(([, metadata]) => metadata[1].flatMap(([, value]) => chString(value ?? '')))),
    ...arrayOffsets(deepArrayTupleValues(ids)),
    ...deepArrayTupleValues(ids).flatMap((tuples) => tuples.flatMap(([id]) => int32LE(id))),
    ...deepArrayTupleValues(ids).flatMap((tuples) => tuples.flatMap(([, metadata]) => chString(metadata[0]))),
    ...deepArrayTupleValues(ids).flatMap((tuples) => tuples.flatMap(([, metadata]) => int32LE(metadata[1][0]))),
    ...deepArrayTupleValues(ids).flatMap((tuples) => tuples.flatMap(([, metadata]) => chString(metadata[1][1]))),
    ...arrayOffsets(nestedArrayTupleMapTupleValues(ids)),
    ...nestedArrayTupleMapTupleValues(ids).flatMap((tuples) => tuples.flatMap(([id]) => int32LE(id))),
    ...arrayOffsets(nestedArrayTupleMapTupleValues(ids).flatMap((tuples) => tuples.map(([, values]) => values))),
    ...nestedArrayTupleMapTupleValues(ids).flatMap((tuples) => tuples.flatMap(([, values]) => values.flatMap(([key]) => chString(key)))),
    ...nestedArrayTupleMapTupleValues(ids).flatMap((tuples) => tuples.flatMap(([, values]) => values.flatMap(([, value]) => chString(value[0])))),
    ...nestedArrayTupleMapTupleValues(ids).flatMap((tuples) => tuples.flatMap(([, values]) => values.flatMap(([, value]) => int32LE(value[1])))),
    ...arrayOffsets(arrayMapValues(ids)),
    ...arrayOffsets(arrayMapValues(ids).flat()),
    ...arrayMapValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.flatMap(([key]) => chString(key)))),
    ...arrayMapValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.map(([, value]) => value === null ? 1 : 0))),
    ...arrayMapValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.flatMap(([, value]) => chString(value ?? '')))),
    ...arrayOffsets(arrayMapArrayValues(ids)),
    ...arrayOffsets(arrayMapArrayValues(ids).flat()),
    ...arrayMapArrayValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.flatMap(([key]) => chString(key)))),
    ...arrayOffsets(arrayMapArrayValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.map(([, values]) => values)))),
    ...arrayMapArrayValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.flatMap(([, values]) => values.flatMap(int32LE)))),
    ...chString('deep_array_128'), ...chString(deepArrayDepthType), 0,
    ...nestedArrayOffsetsAtDepth(deepArrayDepthValues(ids), deepArrayDepth),
    ...deepArrayDepthValues(ids).flat(deepArrayDepth).flatMap(int32LE),
    ...chString('array_map'), ...chString('Array(Map(String, Nullable(String)))'), 0,
    ...arrayOffsets(arrayMapValues(ids)),
    ...arrayOffsets(arrayMapValues(ids).flat()),
    ...arrayMapValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.flatMap(([key]) => chString(key)))),
    ...arrayMapValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.map(([, value]) => value === null ? 1 : 0))),
    ...arrayMapValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.flatMap(([, value]) => chString(value ?? '')))),
    ...chString('array_map_arrays'), ...chString('Array(Map(String, Array(Int32)))'), 0,
    ...arrayOffsets(arrayMapArrayValues(ids)),
    ...arrayOffsets(arrayMapArrayValues(ids).flat()),
    ...arrayMapArrayValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.flatMap(([key]) => chString(key)))),
    ...arrayOffsets(arrayMapArrayValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.map(([, values]) => values)))),
    ...arrayMapArrayValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.flatMap(([, values]) => values.flatMap(int32LE)))),
    ...chString('array_map_tuples'), ...chString('Array(Map(String, Tuple(caption String, score Int32)))'), 0,
    ...arrayOffsets(arrayMapTupleValues(ids)),
    ...arrayOffsets(arrayMapTupleValues(ids).flat()),
    ...arrayMapTupleValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.flatMap(([key]) => chString(key)))),
    ...arrayMapTupleValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.flatMap(([, value]) => chString(value[0])))),
    ...arrayMapTupleValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.flatMap(([, value]) => int32LE(value[1])))),
    ...chString('tuple_array_map_tuples'), ...chString('Tuple(values Array(Map(String, Tuple(caption String, score Int32))))'), 0,
    ...arrayOffsets(arrayMapTupleValues(ids)),
    ...arrayOffsets(arrayMapTupleValues(ids).flat()),
    ...arrayMapTupleValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.flatMap(([key]) => chString(key)))),
    ...arrayMapTupleValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.flatMap(([, value]) => chString(value[0])))),
    ...arrayMapTupleValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.flatMap(([, value]) => int32LE(value[1])))),
    ...chString('array_map_nested'), ...chString('Array(Map(String, Map(Int32, Nullable(String))))'), 0,
    ...arrayOffsets(arrayMapNestedValues(ids)),
    ...arrayOffsets(arrayMapNestedValues(ids).flat()),
    ...arrayMapNestedValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.flatMap(([key]) => chString(key)))),
    ...arrayOffsets(arrayMapNestedValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.map(([, values]) => values)))),
    ...arrayMapNestedValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.flatMap(([, values]) => values.flatMap(([key]) => int32LE(key))))),
    ...arrayMapNestedValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.flatMap(([, values]) => values.map(([, value]) => value === null ? 1 : 0)))),
    ...arrayMapNestedValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.flatMap(([, values]) => values.flatMap(([, value]) => chString(value ?? ''))))),
    ...chString('tuple_array_map_nested'), ...chString('Tuple(values Array(Map(String, Map(Int32, Nullable(String)))))'), 0,
    ...arrayOffsets(arrayMapNestedValues(ids)),
    ...arrayOffsets(arrayMapNestedValues(ids).flat()),
    ...arrayMapNestedValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.flatMap(([key]) => chString(key)))),
    ...arrayOffsets(arrayMapNestedValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.map(([, values]) => values)))),
    ...arrayMapNestedValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.flatMap(([, values]) => values.flatMap(([key]) => int32LE(key))))),
    ...arrayMapNestedValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.flatMap(([, values]) => values.map(([, value]) => value === null ? 1 : 0)))),
    ...arrayMapNestedValues(ids).flatMap((maps) => maps.flatMap((entries) => entries.flatMap(([, values]) => values.flatMap(([, value]) => chString(value ?? ''))))),
    ...chString('array_map_tuple_arrays'), ...chString('Array(Map(String, Array(Tuple(id Int32, label Nullable(String)))))'), 0,
    ...arrayOffsets(arrayMapTupleArraysValues(ids)),
    ...arrayOffsets(arrayMapTupleArraysValues(ids).flat()),
    ...arrayMapTupleArraysValues(ids).flat().flatMap((entries) => entries.flatMap(([key]) => chString(key))),
    ...arrayOffsets(arrayMapTupleArraysValues(ids).flat().flatMap((entries) => entries.map(([, tuples]) => tuples))),
    ...arrayMapTupleArraysValues(ids).flat().flatMap((entries) => entries.flatMap(([, tuples]) => tuples.flatMap(([id]) => int32LE(id)))),
    ...arrayMapTupleArraysValues(ids).flat().flatMap((entries) => entries.flatMap(([, tuples]) => tuples.map(([, label]) => label === null ? 1 : 0))),
    ...arrayMapTupleArraysValues(ids).flat().flatMap((entries) => entries.flatMap(([, tuples]) => tuples.flatMap(([, label]) => chString(label ?? '')))),
    ...chString('tuple_array_map_tuple_arrays'), ...chString('Tuple(values Array(Map(String, Array(Tuple(id Int32, label Nullable(String))))))'), 0,
    ...arrayOffsets(arrayMapTupleArraysValues(ids)),
    ...arrayOffsets(arrayMapTupleArraysValues(ids).flat()),
    ...arrayMapTupleArraysValues(ids).flat().flatMap((entries) => entries.flatMap(([key]) => chString(key))),
    ...arrayOffsets(arrayMapTupleArraysValues(ids).flat().flatMap((entries) => entries.map(([, tuples]) => tuples))),
    ...arrayMapTupleArraysValues(ids).flat().flatMap((entries) => entries.flatMap(([, tuples]) => tuples.flatMap(([id]) => int32LE(id)))),
    ...arrayMapTupleArraysValues(ids).flat().flatMap((entries) => entries.flatMap(([, tuples]) => tuples.map(([, label]) => label === null ? 1 : 0))),
    ...arrayMapTupleArraysValues(ids).flat().flatMap((entries) => entries.flatMap(([, tuples]) => tuples.flatMap(([, label]) => chString(label ?? '')))),
  ];
  const block = [
    ...dataBlock([42], ['a'], [-5], ['-5000000000'], [1], [1.5], [[0x41, 0, 0, 0]], [20000], [-5], [1700000000], [1700000000123], [1], [0], [-1234], [-12345678901234], [1], [0], ['123456789012345678901234567890123456'], ['123456789012345678901234567890123456789012345678901234567890'], [1], ['0'], [1], [0], [[-7, null, 8]], [['line\none', 'quote"']], [[0n, 18446744073709551615n]], [[true, false]], [['ABCD', 'WXYZ']], [[['a', 1], ['quote"', 2]]], [[['x', 'yes'], ['nil', null]]], [[0.1, -2.25, 1000000]], [[1.5, null, -0.5]], [[['half', -0.125], ['million', 1000000]]], [[['yes', 1.25], ['nil', null]]], [[-12345, 7]], [[['max', 1234567890123456789012345678901234567890123456789012345678901234567890n], ['nil', null]]], [[[-2, 'negative'], [1, 'one']]], [[[18446744073709551615n, 'max'], [0n, 'zero']]], [[[1, null], [], [-3, 4]]], [[20000, 20001]], [[-1, null, 1]], [[1700000000, 1700000001]], [[1700000000123, null, -500]], [[[[1, null], [], [-3, 4]], [[5]]]]),
    ...dataBlock(
      [99], ['bc'], [123], ['5000000000'], [0], [-2.25], [[0x57, 0x58, 0x59, 0x5A]], [20001], [10],
      [1700000001], [-500], [0], [7], [54321], [987654321000], [0], [-7654321],
      ['-123456789012345678901234567890123456'],
      ['-123456789012345678901234567890123456789012345678901234567890'],
      [0], ['-12345678901234567890'], [0], [20000],
      [[]], [[]], [[]], [[]], [[]], [[]], [[['last', 'end']]],
      [[]], [[]], [[]], [[]], [[]], [[]], [[]], [[]],
      [[]], [[]], [[]], [[]], [[]],
    ),
    5, // EndOfStream
  ];
  const expectedSetting = Buffer.from([
    ...chString('max_execution_time'), 1, ...chString('60'),
  ]);
  const expectedCustomSetting = Buffer.from([
    ...chString('custom_label'), 2, 9, 0x27, 0x4F, 0x5C, 0x27, ...Buffer.from('Neil'), 0x27,
  ]);
  const expectedParameter = Buffer.from([
    ...chString('name'), 2, 9, 0x27, 0x4F, 0x5C, 0x27, ...Buffer.from('Neil'), 0x27,
  ]);
  const expectedTypedParameters = Buffer.from([
    ...chString('signed'), 2, ...chString("'-42'"),
    ...chString('unsigned'), 2, ...chString("'18446744073709551615'"),
    ...chString('enabled'), 2, ...chString("'1'"),
    ...chString('ratio'), 2, ...chString("'-12.5'"),
    ...chString('ratio32'), 2, ...chString("'0.1'"),
    ...chString('amount'), 2, ...chString("'-12345678901234.5678'"),
    ...chString('amounts'), 2, ...chString("'[-12345678901234.5678, 0.0000]'"),
    ...chString('amounts_by_key'), 2, ...chString("'map(\\'negative\\', -12345678901234.5678, \\'zero\\', 0.0000)'"),
    ...chString('uuid_mapping'), 2, ...chString("'map(\\'first\\', toUUID(\\'00010203-0405-0607-0809-0a0b0c0d0e0f\\'), \\'missing\\', NULL)'"),
    ...chString('timestamp'), 2, ...chString("'1970-01-01 00:00:00.123'"),
    ...chString('signed_array'), 2, ...chString("'[-42, 0, 31]'"),
    ...chString('unsigned_array'), 2, ...chString("'[0, 18446744073709551615]'"),
    ...chString('bool_array'), 2, ...chString("'[1, 0, 1]'"),
    ...chString('float_array'), 2, ...chString("'[0, 1, -0.5]'"),
    ...chString('float32_array'), 2, ...chString("'[0.1, -0.5]'"),
    ...chString('labels'), 2, ...chString("'[\\'alpha\\', \\'beta\\']'"),
    ...chString('mapping'), 2, ...chString("'map(\\'first\\', \\'one\\')'"),
    ...chString('signed_mapping'), 2, ...chString("'map(\\'negative\\', -1, \\'max\\', 9223372036854775807)'"),
    ...chString('unsigned_mapping'), 2, ...chString("'map(\\'zero\\', 0, \\'max\\', 18446744073709551615)'"),
    ...chString('bool_mapping'), 2, ...chString("'map(\\'enabled\\', 1, \\'disabled\\', 0)'"),
    ...chString('float_mapping'), 2, ...chString("'map(\\'fraction\\', -0.5, \\'large\\', 1e+06)'"),
    ...chString('timestamps'), 2, ...chString("'[\\'1970-01-01 00:00:00.123\\', \\'1969-12-31 23:59:59.500\\']'"),
    ...chString('any_payload'), 2, ...chString("'map(\\'numbers\\', [3, 4])'"),
  ]);
  const timezoneQuery = "SELECT toDateTime(1700000000, 'Asia/Jakarta') AS local_time, toDateTime64('2023-11-14 22:13:20.123', 3, 'Asia/Jakarta') AS local_time64, toDateTime64('2024-07-01 02:00:00.456', 3, 'Europe/Amsterdam') AS dst_time64, toDateTime64('2023-11-14 22:13:20.123', 3) AS server_time64, [toDateTime(1700000000, 'Asia/Jakarta')] AS array_time, map('one', toDateTime64('2023-11-14 22:13:20.123', 3, 'Asia/Jakarta')) AS map_time, tuple(toDateTime(1700000000, 'Asia/Jakarta'), toDateTime64('2024-07-01 02:00:00.456', 3, 'Europe/Amsterdam')) AS tuple_time, [[toDateTime64('2023-11-14 22:13:20.123', 3, 'Asia/Jakarta')]] AS nested_array_time, map('one', tuple(toDateTime(1700000000, 'Asia/Jakarta'), toDateTime64('2024-07-01 02:00:00.456', 3, 'Europe/Amsterdam'))) AS map_tuple_time, [toDateTime64('2023-11-14 22:13:20.123', 3)] AS server_array_time, [(1, 'alpha'), (2, 'beta')] AS tuple_array_time, [[(1, 'alpha'), (2, 'beta')], []] AS nested_tuple_array_time, map('group', [(toInt32(1), 'alpha')]) AS map_tuple_array_time, tuple(toInt32(7), CAST([(toInt32(1), 'alpha'), (toInt32(2), 'beta')], 'Array(Tuple(Int32, String))')) AS tuple_array_field, tuple('group', CAST([[(toInt32(3), 'gamma')], []], 'Array(Array(Tuple(Int32, String)))')) AS nested_tuple_array_field, CAST(tuple(CAST([(toInt32(31), ('chapter', (toInt32(41), 'deep-a'))), (toInt32(32), ('verse', CAST(NULL, 'Nullable(Tuple(score Int32, marker String))')))], 'Array(Tuple(id Int32, metadata Tuple(label String, details Nullable(Tuple(score Int32, marker String)))))')), 'Tuple(array_deep_tuple Array(Tuple(id Int32, metadata Tuple(label String, details Nullable(Tuple(score Int32, marker String))))))') AS deep_tuple_array_field";
  const timezoneQueryPacket = nativeQueryRequest(timezoneQuery);
  const arrayMapTupleFieldArraysQuery = "SELECT CAST([map('records', [(toInt32(1), CAST([toInt16(2), toInt16(3)], 'Array(Int16)'), tuple('alpha', toInt16(4)), map('a', toInt16(5))), (toInt32(2), CAST([], 'Array(Int16)'), tuple('beta', toInt16(6)), map('b', toInt16(7)))])], 'Array(Map(String, Array(Tuple(id Int32, scores Array(Int16), metadata Tuple(label String, score Int16), labels Map(String, Int16)))))') AS array_map_tuple_field_arrays";
  const arrayMapTupleFieldArraysQueryPacket = nativeQueryRequest(arrayMapTupleFieldArraysQuery);
  const arrayMapNestedTupleFieldArraysQuery = "SELECT CAST([map('records', [(toInt32(1), CAST([toInt16(2), toInt16(3)], 'Array(Int16)'), tuple('alpha', tuple(toInt16(4), tuple(toInt16(9), tuple(toInt16(12), CAST([toInt16(15), toInt16(16)], 'Array(Int16)'), map('deep', toInt16(11)), map('group', CAST([toInt16(23), toInt16(24)], 'Array(Int16)'), CAST([tuple('riff', toInt16(31)), tuple('solo', toInt16(32))], 'Array(Tuple(kind String, score Int16))'), map('outer', map('inner', CAST([toInt16(41), toInt16(42)], 'Array(Int16)')))))))), map('a', toInt16(5))), (toInt32(2), CAST([], 'Array(Int16)'), tuple('beta', CAST(NULL, 'Nullable(Tuple(score Int16, marker Tuple(depth Int16, leaf Tuple(value Int16, samples Array(Int16), labels Map(String, Int16), buckets Map(String, Array(Int16)), events Array(Tuple(kind String, score Int16)), groups Map(String, Map(String, Array(Int16)))))))')), map('b', toInt16(7)))])], 'Array(Map(String, Array(Tuple(id Int32, scores Array(Int16), metadata Tuple(label String, details Nullable(Tuple(score Int16, marker Tuple(depth Int16, leaf Tuple(value Int16, samples Array(Int16), labels Map(String, Int16), buckets Map(String, Array(Int16)), events Array(Tuple(kind String, score Int16)), groups Map(String, Map(String, Array(Int16)))))))), labels Map(String, Int16)))))') AS array_map_nested_tuple_field_arrays";
  const arrayMapNestedTupleFieldArraysQueryPacket = nativeQueryRequest(arrayMapNestedTupleFieldArraysQuery);
  const nestedArrayTupleFieldQuery = "SELECT CAST([(toInt32(1), CAST([tuple('riff', toInt16(31)), tuple('solo', toInt16(32))], 'Array(Tuple(kind String, score Int16))')), (toInt32(2), CAST([], 'Array(Tuple(kind String, score Int16))'))], 'Array(Tuple(id Int32, events Array(Tuple(kind String, score Int16))))') AS nested_array_tuple_field";
  const nestedArrayTupleFieldQueryPacket = nativeQueryRequest(nestedArrayTupleFieldQuery);
  const deepArrayTupleFieldQuery = "SELECT CAST([(toInt32(1), CAST([tuple('riff', CAST([tuple(toInt16(11))], 'Array(Tuple(code Int16))')), tuple('solo', CAST([], 'Array(Tuple(code Int16))'))], 'Array(Tuple(kind String, attempts Array(Tuple(code Int16))))'))], 'Array(Tuple(id Int32, events Array(Tuple(kind String, attempts Array(Tuple(code Int16))))))') AS deep_array_tuple_field";
  const deepArrayTupleFieldQueryPacket = nativeQueryRequest(deepArrayTupleFieldQuery);
  const fourLevelArrayTupleFieldQuery = "SELECT CAST([(toInt32(1), CAST([tuple('riff', CAST([tuple(toInt16(11), CAST([tuple(toInt16(111)), tuple(toInt16(112))], 'Array(Tuple(value Int16))')), tuple(toInt16(12), CAST([], 'Array(Tuple(value Int16))'))], 'Array(Tuple(code Int16, details Array(Tuple(value Int16)))))')), tuple('solo', CAST([], 'Array(Tuple(code Int16, details Array(Tuple(value Int16)))))'))], 'Array(Tuple(kind String, attempts Array(Tuple(code Int16, details Array(Tuple(value Int16))))))')), (toInt32(2), CAST([], 'Array(Tuple(kind String, attempts Array(Tuple(code Int16, details Array(Tuple(value Int16))))))'))], 'Array(Tuple(id Int32, events Array(Tuple(kind String, attempts Array(Tuple(code Int16, details Array(Tuple(value Int16))))))))') AS four_level_array_tuple_field";
  const fourLevelArrayTupleFieldQueryPacket = nativeQueryRequest(fourLevelArrayTupleFieldQuery);
  const fiveLevelArrayTupleFieldQuery = "SELECT CAST([(toInt32(1), CAST([tuple('riff', CAST([tuple(toInt16(11), CAST([tuple(toInt16(111), CAST([tuple(toInt16(1111)), tuple(toInt16(1112))], 'Array(Tuple(flag Int16))')), tuple(toInt16(112), CAST([], 'Array(Tuple(flag Int16))'))], 'Array(Tuple(value Int16, markers Array(Tuple(flag Int16))))')), tuple(toInt16(12), CAST([], 'Array(Tuple(value Int16, markers Array(Tuple(flag Int16)))))'))], 'Array(Tuple(code Int16, details Array(Tuple(value Int16, markers Array(Tuple(flag Int16))))))')), tuple('solo', CAST([], 'Array(Tuple(code Int16, details Array(Tuple(value Int16, markers Array(Tuple(flag Int16))))))'))], 'Array(Tuple(kind String, attempts Array(Tuple(code Int16, details Array(Tuple(value Int16, markers Array(Tuple(flag Int16))))))))')), (toInt32(2), CAST([], 'Array(Tuple(kind String, attempts Array(Tuple(code Int16, details Array(Tuple(value Int16, markers Array(Tuple(flag Int16))))))))'))], 'Array(Tuple(id Int32, events Array(Tuple(kind String, attempts Array(Tuple(code Int16, details Array(Tuple(value Int16, markers Array(Tuple(flag Int16))))))))))') AS five_level_array_tuple_field";
  const fiveLevelArrayTupleFieldQueryPacket = nativeQueryRequest(fiveLevelArrayTupleFieldQuery);
  const timezoneResultBlock = Buffer.from([
    1, 0, 1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0,
    16, 1,
    ...chString('local_time'), ...chString("DateTime('Asia/Jakarta')"), 0, ...uint32LE(1700000000),
    ...chString('local_time64'), ...chString("DateTime64(3, 'Asia/Jakarta')"), 0, ...int64LE(1700000000123),
    ...chString('dst_time64'), ...chString("DateTime64(3, 'Europe/Amsterdam')"), 0, ...int64LE(1719792000456),
    ...chString('server_time64'), ...chString('DateTime64(3)'), 0, ...int64LE(1700000000123),
    ...chString('array_time'), ...chString("Array(DateTime('Asia/Jakarta'))"), 0, ...uint64LE(1), ...uint32LE(1700000000),
    ...chString('map_time'), ...chString("Map(String, DateTime64(3, 'Asia/Jakarta'))"), 0,
    ...uint64LE(1), ...chString('one'), ...int64LE(1700000000123),
    ...chString('tuple_time'), ...chString("Tuple(DateTime('Asia/Jakarta'), DateTime64(3, 'Europe/Amsterdam'))"), 0,
    ...uint32LE(1700000000), ...int64LE(1719792000456),
    ...chString('nested_array_time'), ...chString("Array(Array(DateTime64(3, 'Asia/Jakarta')))"), 0,
    ...uint64LE(1), ...uint64LE(1), ...int64LE(1700000000123),
    ...chString('map_tuple_time'), ...chString("Map(String, Tuple(DateTime('Asia/Jakarta'), DateTime64(3, 'Europe/Amsterdam')))"), 0,
    ...uint64LE(1), ...chString('one'), ...uint32LE(1700000000), ...int64LE(1719792000456),
    ...chString('server_array_time'), ...chString('Array(DateTime64(3))'), 0, ...uint64LE(1), ...int64LE(1700000000123),
    ...chString('tuple_array_time'), ...chString('Array(Tuple(Int32, String))'), 0,
    ...uint64LE(2), 1, 0, 0, 0, 2, 0, 0, 0, ...chString('alpha'), ...chString('beta'),
    ...chString('nested_tuple_array_time'), ...chString('Array(Array(Tuple(Int32, String)))'), 0,
    ...uint64LE(2), ...uint64LE(2), ...uint64LE(2),
    1, 0, 0, 0, 2, 0, 0, 0, ...chString('alpha'), ...chString('beta'),
    ...chString('map_tuple_array_time'), ...chString('Map(String, Array(Tuple(Int32, String)))'), 0,
    ...uint64LE(1), ...chString('group'), ...uint64LE(1), 1, 0, 0, 0, ...chString('alpha'),
    ...chString('tuple_array_field'), ...chString('Tuple(Int32, Array(Tuple(Int32, String)))'), 0,
    ...int32LE(7), ...uint64LE(2), ...int32LE(1), ...int32LE(2), ...chString('alpha'), ...chString('beta'),
    ...chString('nested_tuple_array_field'), ...chString('Tuple(String, Array(Array(Tuple(Int32, String))))'), 0,
    ...chString('group'), ...uint64LE(2), ...uint64LE(1), ...uint64LE(1), ...int32LE(3), ...chString('gamma'),
    ...chString('deep_tuple_array_field'), ...chString('Tuple(array_deep_tuple Array(Tuple(id Int32, metadata Tuple(label String, details Nullable(Tuple(score Int32, marker String))))))'), 0,
    ...uint64LE(2), ...int32LE(31), ...int32LE(32), ...chString('chapter'), ...chString('verse'),
    0, 1, ...int32LE(41), ...int32LE(0), ...chString('deep-a'), ...chString(''),
    5,
  ]);
  const arrayMapTupleFieldArraysResultBlock = Buffer.from([
    1, 0, 1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0,
    1, 1,
    ...chString('array_map_tuple_field_arrays'), ...chString('Array(Map(String, Array(Tuple(id Int32, scores Array(Int16), metadata Tuple(label String, score Int16), labels Map(String, Int16)))))'), 0,
    ...uint64LE(1), ...uint64LE(1), ...chString('records'), ...uint64LE(2),
    ...int32LE(1), ...int32LE(2), ...uint64LE(2), ...uint64LE(2), 2, 0, 3, 0,
    ...chString('alpha'), ...chString('beta'), 4, 0, 6, 0,
    ...uint64LE(1), ...uint64LE(2), ...chString('a'), ...chString('b'), 5, 0, 7, 0,
    5,
  ]);
  const arrayMapNestedTupleFieldArraysResultBlock = Buffer.from([
    1, 0, 1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0,
    1, 1,
    ...chString('array_map_nested_tuple_field_arrays'), ...chString('Array(Map(String, Array(Tuple(id Int32, scores Array(Int16), metadata Tuple(label String, details Nullable(Tuple(score Int16, marker Tuple(depth Int16, leaf Tuple(value Int16, samples Array(Int16), labels Map(String, Int16), buckets Map(String, Array(Int16)), events Array(Tuple(kind String, score Int16)), groups Map(String, Map(String, Array(Int16)))))))), labels Map(String, Int16)))))'), 0,
    ...uint64LE(1), ...uint64LE(1), ...chString('records'), ...uint64LE(2),
    ...int32LE(1), ...int32LE(2),
    ...uint64LE(2), ...uint64LE(2), 2, 0, 3, 0,
    ...chString('alpha'), ...chString('beta'),
    0, 1, 4, 0, 6, 0, 9, 0, 10, 0, 12, 0, 13, 0,
    ...uint64LE(2), ...uint64LE(2), 15, 0, 16, 0,
    ...uint64LE(1), ...uint64LE(1), ...chString('deep'), 11, 0,
    ...uint64LE(1), ...uint64LE(1), ...chString('group'),
    ...uint64LE(2), 23, 0, 24, 0,
    ...uint64LE(2), ...uint64LE(2), ...chString('riff'), ...chString('solo'), 31, 0, 32, 0, ...uint64LE(1), ...uint64LE(1), ...chString('outer'), ...uint64LE(1), ...chString('inner'), ...uint64LE(2), 41, 0, 42, 0,
    ...uint64LE(1), ...uint64LE(2), ...chString('a'), ...chString('b'), 5, 0, 7, 0,
    5,
  ]);
  const nestedArrayTupleFieldResultBlock = Buffer.from([
    1, 0, 1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0,
    1, 1,
    ...chString('nested_array_tuple_field'), ...chString('Array(Tuple(id Int32, events Array(Tuple(kind String, score Int16))))'), 0,
    ...uint64LE(2),
    ...int32LE(1), ...int32LE(2),
    ...uint64LE(2), ...uint64LE(2),
    ...chString('riff'), ...chString('solo'),
    ...uint16LE(31), ...uint16LE(32),
    5,
  ]);
  const deepArrayTupleFieldResultBlock = Buffer.from([
    1, 0, 1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0,
    1, 1,
    ...chString('deep_array_tuple_field'), ...chString('Array(Tuple(id Int32, events Array(Tuple(kind String, attempts Array(Tuple(code Int16))))))'), 0,
    ...uint64LE(1),
    ...int32LE(1),
    ...uint64LE(2),
    ...chString('riff'), ...chString('solo'),
    ...uint64LE(1), ...uint64LE(1),
    ...uint16LE(11),
    5,
  ]);
  const fourLevelArrayTupleFieldResultBlock = Buffer.from([
    1, 0, 1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0,
    1, 1,
    ...chString('four_level_array_tuple_field'), ...chString('Array(Tuple(id Int32, events Array(Tuple(kind String, attempts Array(Tuple(code Int16, details Array(Tuple(value Int16))))))))'), 0,
    ...uint64LE(2),
    ...int32LE(1), ...int32LE(2),
    ...uint64LE(2), ...uint64LE(2),
    ...chString('riff'), ...chString('solo'),
    ...uint64LE(2), ...uint64LE(2),
    ...uint16LE(11), ...uint16LE(12),
    ...uint64LE(2), ...uint64LE(2),
    ...uint16LE(111), ...uint16LE(112),
    5,
  ]);
  const fiveLevelArrayTupleFieldResultBlock = Buffer.from([
    1, 0, 1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0,
    1, 1,
    ...chString('five_level_array_tuple_field'), ...chString('Array(Tuple(id Int32, events Array(Tuple(kind String, attempts Array(Tuple(code Int16, details Array(Tuple(value Int16, markers Array(Tuple(flag Int16))))))))))'), 0,
    ...uint64LE(2),
    ...int32LE(1), ...int32LE(2),
    ...uint64LE(2), ...uint64LE(2),
    ...chString('riff'), ...chString('solo'),
    ...uint64LE(2), ...uint64LE(2),
    ...uint16LE(11), ...uint16LE(12),
    ...uint64LE(2), ...uint64LE(2),
    ...uint16LE(111), ...uint16LE(112),
    ...uint64LE(2), ...uint64LE(2),
    ...uint16LE(1111), ...uint16LE(1112),
    5,
  ]);
  const emptyBlock = [1, 0, 1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0, 0, 0, 5];
  const emptyClientData = Buffer.from([2, 0, 1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0, 0, 0]);
  const insertQuery = 'INSERT INTO test (id, name, active, delta, delta32, count32, delta16, count16, delta8, count8, ratio32, ratio64, date, date32, time, time64, uuid, ipv4, ipv6, fixed, amount, nums, labels, uuid_arrays)';
  const insertQueryPacket = nativeQueryRequest(insertQuery);
  const insertRowsPacket = Buffer.from([
    2, 0, 1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0, 24, 2,
    ...chString('id'), ...chString('UInt64'), 0, 42, 0, 0, 0, 0, 0, 0, 0, 99, 0, 0, 0, 0, 0, 0, 0,
    ...chString('name'), ...chString('String'), 0, ...chString('a'), ...chString('bc'),
    ...chString('active'), ...chString('Bool'), 0, 1, 0,
    ...chString('delta'), ...chString('Int64'), 0, ...int64LE(-5), ...int64LE(123),
    ...chString('delta32'), ...chString('Int32'), 0, 0xFB, 0xFF, 0xFF, 0xFF, 123, 0, 0, 0,
    ...chString('count32'), ...chString('UInt32'), 0, 0x70, 0x11, 0x01, 0x00, 0xFF, 0xFF, 0xFF, 0xFF,
    ...chString('delta16'), ...chString('Int16'), 0, 0x00, 0x80, 0xFF, 0x7F,
    ...chString('count16'), ...chString('UInt16'), 0, 0x00, 0x00, 0xFF, 0xFF,
    ...chString('delta8'), ...chString('Int8'), 0, 0x80, 0x7F,
    ...chString('count8'), ...chString('UInt8'), 0, 0x00, 0xFF,
    ...chString('ratio32'), ...chString('Float32'), 0, 0xCD, 0xCC, 0xCC, 0x3D, 0x00, 0x00, 0x20, 0xC0,
    ...chString('ratio64'), ...chString('Float64'), 0,
    0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF8, 0x3F,
    0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xD0, 0xBF,
    ...chString('date'), ...chString('Date'), 0, 0x00, 0x00, 0x20, 0x4E,
    ...chString('date32'), ...chString('Date32'), 0, 0xFF, 0xFF, 0xFF, 0xFF, 0x40, 0xE2, 0x01, 0x00,
    ...chString('time'), ...chString('DateTime'), 0, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF1, 0x53, 0x65,
    ...chString('time64'), ...chString('DateTime64(3)'), 0,
    0x15, 0xCD, 0x5B, 0x07, 0x00, 0x00, 0x00, 0x00, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF,
    ...chString('uuid'), ...chString('UUID'), 0,
    7, 6, 5, 4, 3, 2, 1, 0, 15, 14, 13, 12, 11, 10, 9, 8,
    23, 22, 21, 20, 19, 18, 17, 16, 31, 30, 29, 28, 27, 26, 25, 24,
    ...chString('ipv4'), ...chString('IPv4'), 0, 2, 1, 0xA8, 0xC0, 8, 8, 8, 8,
    ...chString('ipv6'), ...chString('IPv6'), 0,
    0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15,
    0xF0, 0xE1, 0xD2, 0xC3, 0xB4, 0xA5, 0x96, 0x87, 0x78, 0x69, 0x5A, 0x4B, 0x3C, 0x2D, 0x1E, 0x0F,
    ...chString('fixed'), ...chString('FixedString(4)'), 0,
    0x78, 0, 0, 0, 0x64, 0x61, 0x74, 0x61,
    ...chString('amount'), ...chString('Decimal(9, 2)'), 0,
    0xD2, 0x04, 0, 0, 0xCE, 0xFF, 0xFF, 0xFF,
    ...chString('nums'), ...chString('Array(Int64)'), 0,
    ...uint64LE(2), ...uint64LE(2), ...int64LE(1), ...int64LE(2),
    ...chString('labels'), ...chString('Array(String)'), 0,
    ...uint64LE(2), ...uint64LE(2), ...chString('ok'), ...chString(''),
    ...chString('uuid_arrays'), ...chString('Array(UUID)'), 0,
    ...uint64LE(2), ...uint64LE(2),
    0xA7, 0xA6, 0xA5, 0xA4, 0xA3, 0xA2, 0xA1, 0xA0, 0xAF, 0xAE, 0xAD, 0xAC, 0xAB, 0xAA, 0xA9, 0xA8,
    0xB7, 0xB6, 0xB5, 0xB4, 0xB3, 0xB2, 0xB1, 0xB0, 0xBF, 0xBE, 0xBD, 0xBC, 0xBB, 0xBA, 0xB9, 0xB8,
  ]);
  const insertSamplePacket = Buffer.from([
    1, 0, 1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0, 24, 0,
    ...chString('id'), ...chString('UInt64'), 0,
    ...chString('name'), ...chString('String'), 0,
    ...chString('active'), ...chString('Bool'), 0,
    ...chString('delta'), ...chString('Int64'), 0,
    ...chString('delta32'), ...chString('Int32'), 0,
    ...chString('count32'), ...chString('UInt32'), 0,
    ...chString('delta16'), ...chString('Int16'), 0,
    ...chString('count16'), ...chString('UInt16'), 0,
    ...chString('delta8'), ...chString('Int8'), 0,
    ...chString('count8'), ...chString('UInt8'), 0,
    ...chString('ratio32'), ...chString('Float32'), 0,
    ...chString('ratio64'), ...chString('Float64'), 0,
    ...chString('date'), ...chString('Date'), 0,
    ...chString('date32'), ...chString('Date32'), 0,
    ...chString('time'), ...chString('DateTime'), 0,
    ...chString('time64'), ...chString('DateTime64(3)'), 0,
    ...chString('uuid'), ...chString('UUID'), 0,
    ...chString('ipv4'), ...chString('IPv4'), 0,
    ...chString('ipv6'), ...chString('IPv6'), 0,
    ...chString('fixed'), ...chString('FixedString(4)'), 0,
    ...chString('amount'), ...chString('Decimal(9, 2)'), 0,
    ...chString('nums'), ...chString('Array(Int64)'), 0,
    ...chString('labels'), ...chString('Array(String)'), 0,
    ...chString('uuid_arrays'), ...chString('Array(UUID)'), 0,
  ]);
  let timezoneQueryCount = 0;
  const handleClickHouseSocket = (socket, useTimezoneServer = false) => {
    if (!socketIds.has(socket)) socketIds.set(socket, nextSocketId++);
    const socketId = socketIds.get(socket);
    sockets.add(socket);
    socket.once('close', () => {
      sockets.delete(socket);
      if (nativePoolSockets.has(socketId)) nativePoolClosedSockets.add(socketId);
    });
    socket.on('error', (error) => {
      if (error.code !== 'ECONNRESET' && error.code !== 'EPIPE') serverError = error;
    });
    let helloReceived = false;
    let pending = Buffer.alloc(0);
    let insertState = 0;
    socket.on('data', (chunk) => {
      if (!helloReceived) {
        helloReceived = true;
        socket.write(useTimezoneServer ? timezoneServerHello : serverHello);
        return;
      }
      pending = Buffer.concat([pending, chunk]);
      if (pending[0] === 0) pending = pending.subarray(1); // client addendum
      while (insertState !== 0) {
        const expectedPacket = insertState === 1 ? insertRowsPacket : emptyClientData;
        if (pending.length < expectedPacket.length) return;
        if (!pending.subarray(0, expectedPacket.length).equals(expectedPacket)) {
          serverError = new Error(insertState === 1
            ? 'ClickHouse native insert row block differed from the reviewed fixture'
            : 'ClickHouse native insert terminator differed from the reviewed empty block');
          socket.destroy();
          return;
        }
        pending = pending.subarray(expectedPacket.length);
        if (insertState === 1) {
          insertState = 2;
        } else {
          insertState = 0;
          socket.write(Buffer.from([5])); // EndOfStream
        }
      }
      if (queryCount === 4 && pending[0] === 1) {
        if (pending.length < insertQueryPacket.length) return;
        if (!pending.subarray(0, insertQueryPacket.length).equals(insertQueryPacket)) {
          serverError = new Error('ClickHouse native insert query differed from the reviewed fixture');
          socket.destroy();
          return;
        }
        const initialDataOffset = insertQueryPacket.length;
        if (pending.length < initialDataOffset + emptyClientData.length) return;
        if (!pending.subarray(initialDataOffset, initialDataOffset + emptyClientData.length).equals(emptyClientData)) {
          serverError = new Error('ClickHouse native insert did not begin with an empty ClientData block');
          socket.destroy();
          return;
        }
        queryCount++;
        pending = pending.subarray(initialDataOffset + emptyClientData.length);
        insertState = 1;
        socket.write(insertSamplePacket);
        return;
      }
      if (pending[0] === 1) {
        if (useTimezoneServer) {
          const expectedPacket = timezoneQueryCount === 0
            ? timezoneQueryPacket
            : timezoneQueryCount === 1
              ? arrayMapTupleFieldArraysQueryPacket
              : timezoneQueryCount === 2
                ? arrayMapNestedTupleFieldArraysQueryPacket
                : timezoneQueryCount === 3
                  ? nestedArrayTupleFieldQueryPacket
                : timezoneQueryCount === 4
                  ? deepArrayTupleFieldQueryPacket
                : timezoneQueryCount === 5
                  ? fourLevelArrayTupleFieldQueryPacket
                  : fiveLevelArrayTupleFieldQueryPacket;
          const resultBlock = timezoneQueryCount === 0
            ? timezoneResultBlock
            : timezoneQueryCount === 1
              ? arrayMapTupleFieldArraysResultBlock
              : timezoneQueryCount === 2
                ? arrayMapNestedTupleFieldArraysResultBlock
                : timezoneQueryCount === 3
                  ? nestedArrayTupleFieldResultBlock
                : timezoneQueryCount === 4
                  ? deepArrayTupleFieldResultBlock
                : timezoneQueryCount === 5
                  ? fourLevelArrayTupleFieldResultBlock
                  : fiveLevelArrayTupleFieldResultBlock;
          if (pending.length < expectedPacket.length) return;
          if (!pending.subarray(0, expectedPacket.length).equals(expectedPacket)) {
            serverError = new Error(timezoneQueryCount === 0
              ? 'ClickHouse timezone query differed from the reviewed fixture'
              : timezoneQueryCount === 1
                ? 'ClickHouse array/tuple field query differed from the reviewed fixture'
                : timezoneQueryCount === 2
                  ? 'ClickHouse nested tuple field query differed from the reviewed fixture'
                  : timezoneQueryCount === 3
                    ? 'ClickHouse nested Array(Tuple) field query differed from the reviewed fixture'
                    : timezoneQueryCount === 4
                      ? 'ClickHouse deep Array(Tuple) field query differed from the reviewed fixture'
                    : timezoneQueryCount === 5
                      ? 'ClickHouse four-level Array(Tuple) field query differed from the reviewed fixture'
                      : 'ClickHouse five-level Array(Tuple) field query differed from the reviewed fixture');
            socket.destroy();
            return;
          }
          timezoneQueryCount++;
          pending = Buffer.alloc(0);
          socket.write(resultBlock);
          return;
        }
        const compressedQueryText = Buffer.from('SELECT 42');
        const compressedQueryOffset = pending.indexOf(compressedQueryText);
        const compressedQuery = compressedQueryOffset >= 2 && pending[compressedQueryOffset - 2] === 1;
        if (compressedQuery) {
          const clientDataMarker = Buffer.from([2, 0]);
          const clientDataOffset = pending.indexOf(
            clientDataMarker,
            compressedQueryOffset + compressedQueryText.length + 1,
          );
          if (clientDataOffset < 0) return;
          const frameOffset = clientDataOffset + clientDataMarker.length;
          if (pending.length < frameOffset + 25) return;
          const compressedSize = pending.readUInt32LE(frameOffset + 17);
          const originalSize = pending.readUInt32LE(frameOffset + 21);
          const frameLength = 16 + compressedSize;
          if (compressedSize < 9 || compressedSize > 16777216) {
            serverError = new Error('ClickHouse compressed query sent an invalid frame size');
            socket.destroy();
            return;
          }
          if (pending.length < frameOffset + frameLength) return;
          const frame = pending.subarray(frameOffset, frameOffset + frameLength);
          const emptyBlockPayload = Buffer.from([1, 0, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0, 0, 0]);
          const compressedEmptyBlockPayload = Buffer.concat([Buffer.from([0xA0]), emptyBlockPayload]);
          const expectedCodec = queryCount === 5 ? 0x82 : (queryCount === 6 || queryCount === 8) ? 0x90 : 0;
          const expectedLz4Payload = frame[16] === 0x82 && frame.subarray(25).equals(compressedEmptyBlockPayload);
          const expectedZstdPayload = frame[16] === 0x90
            && frame.subarray(25, 29).equals(Buffer.from([0x28, 0xB5, 0x2F, 0xFD]));
          if (!expectedCodec || frame[16] !== expectedCodec || originalSize !== emptyBlockPayload.length
              || (expectedCodec === 0x82 && !expectedLz4Payload)
              || (expectedCodec === 0x90 && !expectedZstdPayload)) {
            serverError = new Error('ClickHouse compressed query did not send the expected empty LZ4 or ZSTD block');
            socket.destroy();
            return;
          }
          queryCount++;
          pending = Buffer.alloc(0);
          socket.write(Buffer.concat([Buffer.from([1, 0]), frame, Buffer.from([5])]));
          return;
        }
        if (queryCount === 1 && (!pending.includes(expectedSetting)
            || !pending.includes(expectedCustomSetting) || !pending.includes(expectedParameter))) return;
        if (queryCount === 2 && !pending.includes(expectedTypedParameters)) return;
        if (queryCount >= 9) {
          if (!pending.includes(Buffer.from('SELECT 42'))) {
            serverError = new Error('ClickHouse native pool query differed from the reviewed fixture');
            socket.destroy();
            return;
          }
          nativePoolQueryCount++;
          nativePoolSockets.add(socketId);
          nativePoolQueriesPerSocket.set(socketId, (nativePoolQueriesPerSocket.get(socketId) ?? 0) + 1);
        }
        queryCount++;
        pending = Buffer.alloc(0);
        if (queryCount === 1 || queryCount === 2 || queryCount === 3 || queryCount === 8) socket.write(Buffer.from(block));
        else if (queryCount === 4) socket.write(Buffer.from(emptyBlock));
        else if (queryCount >= 10 && queryCount <= 12) socket.write(Buffer.from(emptyBlock));
      }
    });
  };
  const certificate = testCertificate('clickhouse');
  const hostnameMismatchCertificate = testCertificate('clickhouse-hostname', '127.0.0.2');
  const server = net.createServer(handleClickHouseSocket);
  const timezoneServer = net.createServer((socket) => handleClickHouseSocket(socket, true));
  const tlsServer = nodeTls.createServer({
    key: readFileSync(certificate.keyPath),
    cert: readFileSync(certificate.certificatePath),
    minVersion: 'TLSv1.3',
    maxVersion: 'TLSv1.3',
  }, handleClickHouseSocket);
  const hostnameMismatchServer = nodeTls.createServer({
    key: readFileSync(hostnameMismatchCertificate.keyPath),
    cert: readFileSync(hostnameMismatchCertificate.certificatePath),
    minVersion: 'TLSv1.3',
    maxVersion: 'TLSv1.3',
  }, (socket) => {
    hostnameMismatchAccepted = true;
    socket.destroy();
  });
  hostnameMismatchServer.on('connection', () => hostnameMismatchConnections++);
  hostnameMismatchServer.on('tlsClientError', () => {});
  await new Promise((resolve, reject) => {
    server.once('error', reject);
    server.listen(0, '127.0.0.1', resolve);
  });
  const port = server.address().port;
  await new Promise((resolve, reject) => {
    timezoneServer.once('error', reject);
    timezoneServer.listen(0, '127.0.0.1', resolve);
  });
  const timezonePort = timezoneServer.address().port;
  await new Promise((resolve, reject) => {
    tlsServer.once('error', reject);
    tlsServer.listen(0, '127.0.0.1', resolve);
  });
  const tlsPort = tlsServer.address().port;
  await new Promise((resolve, reject) => {
    hostnameMismatchServer.once('error', reject);
    hostnameMismatchServer.listen(0, '127.0.0.1', resolve);
  });
  const hostnameMismatchPort = hostnameMismatchServer.address().port;
  const file = 'D/Ch/Native/Native_integration.goose';
  console.log(`Goose integration run: ${file}`);
  let status = 1;
  try {
    const child = spawn(goose, ['run', file], {
      cwd: root,
      env: {
        ...process.env,
        GOTRO_CLICKHOUSE_TEST_PORT: String(port),
        GOTRO_CLICKHOUSE_TIMEZONE_TEST_PORT: String(timezonePort),
        GOTRO_CLICKHOUSE_TLS_TEST_PORT: String(tlsPort),
        GOTRO_CLICKHOUSE_TLS_CA: certificate.certificatePath,
        GOTRO_CLICKHOUSE_TLS_MISMATCH_PORT: String(hostnameMismatchPort),
        GOTRO_CLICKHOUSE_TLS_MISMATCH_CA: hostnameMismatchCertificate.certificatePath,
      },
      stdio: 'inherit',
    });
    status = await new Promise((resolve, reject) => {
      child.once('error', reject);
      child.once('close', (code) => resolve(code ?? 1));
    });
    if (status === 0) {
      const poolFile = 'D/Ch/Native/Native_pool.integration.goose';
      const { executable, directory } = buildGooseProgram(poolFile, 'gotro-clickhouse-native-pool-');
      console.log(`Goose integration run: ${poolFile}`);
      try {
        const poolChild = spawn(executable, [], {
          cwd: root,
          env: { ...process.env, GOTRO_CLICKHOUSE_NATIVE_POOL_PORT: String(port) },
          stdio: 'inherit',
        });
        status = await new Promise((resolve, reject) => {
          poolChild.once('error', reject);
          poolChild.once('close', (code) => resolve(code ?? 1));
        });
      } finally {
        rmSync(directory, { recursive: true, force: true });
      }
    }
    const closeDeadline = Date.now() + 1000;
    while (nativePoolClosedSockets.size < nativePoolSockets.size && Date.now() < closeDeadline) {
      await new Promise((resolve) => setTimeout(resolve, 10));
    }
  } finally {
    for (const socket of sockets) socket.destroy();
    await new Promise((resolve) => server.close(resolve));
    await new Promise((resolve) => timezoneServer.close(resolve));
    await new Promise((resolve) => tlsServer.close(resolve));
    await new Promise((resolve) => hostnameMismatchServer.close(resolve));
    rmSync(certificate.directory, { recursive: true, force: true });
    rmSync(hostnameMismatchCertificate.directory, { recursive: true, force: true });
  }
  if (status !== 0 || queryCount !== 12 || nativePoolQueryCount !== 3 || nativePoolSockets.size !== 2
      || ![...nativePoolQueriesPerSocket.values()].some((count) => count >= 2)
      || nativePoolClosedSockets.size !== nativePoolSockets.size
      || timezoneQueryCount !== 7 || serverError !== null
      || hostnameMismatchConnections !== 1 || hostnameMismatchAccepted) {
    if (queryCount !== 12 || nativePoolQueryCount !== 3 || nativePoolSockets.size !== 2
        || nativePoolClosedSockets.size !== nativePoolSockets.size) {
      console.error(`Expected nine direct and three pooled ClickHouse queries across two closed lane sockets; got total=${queryCount}, pooled=${nativePoolQueryCount}, sockets=${nativePoolSockets.size}, closed=${nativePoolClosedSockets.size}`);
    }
    if (timezoneQueryCount !== 7) console.error(`Expected seven ClickHouse timezone queries, got ${timezoneQueryCount}`);
    if (serverError !== null) console.error(`Unexpected ClickHouse peer socket error: ${serverError.message}`);
    if (hostnameMismatchConnections !== 1 || hostnameMismatchAccepted) {
      console.error('ClickHouse native TLS peer did not reject the trusted certificate with the mismatched IP SAN');
    }
    process.exitCode = status || 1;
  }
}

async function runClickHouseHttpMigrationIntegration() {
  const columnsQuery = (table) => `SELECT name, type, position FROM system.columns WHERE database = currentDatabase() AND table = '${table}' ORDER BY position FORMAT JSON`;
  const expected = [
    {
      method: 'POST', url: '/?database=analytics',
      body: 'CREATE TABLE IF NOT EXISTS direct (\nid UInt64 CODEC(LZ4),\ncreated_at DateTime CODEC(LZ4),\nuser_id UInt32 CODEC(LZ4)\n) ENGINE = MergeTree()\nORDER BY (id)',
      response: '',
    },
    {
      method: 'POST', url: '/?database=analytics',
      body: 'CREATE TABLE IF NOT EXISTS songs (\nid UInt64 CODEC(LZ4HC),\ncreated_at DateTime CODEC(LZ4HC),\nuser_id UInt32 CODEC(LZ4HC)\n) ENGINE = ReplacingMergeTree()\nORDER BY (id)',
      response: '',
    },
    {
      method: 'POST', url: '/?database=analytics', body: columnsQuery('songs'),
      response: '{"data":[{"name":"id","type":"UInt64","position":1},{"name":"old_name","type":"String","position":2}]}',
    },
    {
      method: 'POST', url: '/?database=analytics',
      body: 'ALTER TABLE songs RENAME COLUMN old_name TO created_at',
      response: 'Code: 62. DB::Exception: syntax error',
    },
    {
      method: 'POST', url: '/?database=analytics',
      body: 'ALTER TABLE songs MODIFY COLUMN created_at DateTime',
      response: '',
    },
    {
      method: 'POST', url: '/?database=analytics',
      body: 'ALTER TABLE songs ADD COLUMN user_id UInt32 CODEC(LZ4HC)',
      response: '',
    },
    {
      method: 'POST', url: '/?database=analytics',
      body: 'CREATE TABLE IF NOT EXISTS after_error (\nid UInt64 CODEC(LZ4HC),\ncreated_at DateTime CODEC(LZ4HC),\nuser_id UInt32 CODEC(LZ4HC)\n) ENGINE = ReplacingMergeTree()\nORDER BY (id)',
      response: '',
    },
    {
      method: 'POST', url: '/?database=analytics', body: columnsQuery('after_error'),
      response: '{"data":[]}',
    },
    {
      method: 'POST', url: '/?database=analytics',
      body: 'ALTER TABLE after_error ADD COLUMN id UInt64 CODEC(LZ4HC)',
      response: '',
    },
    {
      method: 'POST', url: '/?database=analytics',
      body: 'ALTER TABLE after_error ADD COLUMN created_at DateTime CODEC(LZ4HC)',
      response: '',
    },
    {
      method: 'POST', url: '/?database=analytics',
      body: 'ALTER TABLE after_error ADD COLUMN user_id UInt32 CODEC(LZ4HC)',
      response: '',
    },
    {
      method: 'POST', url: '/?database=analytics', body: columnsQuery('songs'),
      response: '{"data":[{"name":"id","type":"UInt64","position":1},{"name":"created_at","type":"DateTime","position":2},{"name":"user_id","type":"UInt32","position":3}]}',
    },
    {
      method: 'POST', url: '/?database=analytics', body: columnsQuery('after_error'),
      response: '{"data":[{"name":"id","type":"UInt64","position":1},{"name":"created_at","type":"DateTime","position":2},{"name":"user_id","type":"UInt32","position":3}]}',
    },
    {
      method: 'POST', url: '/?database=analytics',
      body: 'CREATE MATERIALIZED VIEW IF NOT EXISTS daily_songs\nENGINE = AggregatingMergeTree()\nPARTITION BY (event_date)\nORDER BY (event_date)\nAS SELECT toDate(created_at) AS event_date, count() AS total\nFROM songs',
      response: '',
    },
    {
      method: 'POST', url: '/?database=analytics',
      body: 'CREATE TABLE IF NOT EXISTS broken (\nid UInt64 CODEC(LZ4HC),\ncreated_at DateTime CODEC(LZ4HC),\nuser_id UInt32 CODEC(LZ4HC)\n) ENGINE = ReplacingMergeTree()\nORDER BY (id)',
      response: 'Code: 62. DB::Exception: syntax error',
    },
  ];
  const sockets = new Set();
  let requestCount = 0;
  let serverError = null;
  const server = httpServer.createServer((request, response) => {
    if (!sockets.has(request.socket)) {
      sockets.add(request.socket);
      request.socket.once('close', () => sockets.delete(request.socket));
    }
    const chunks = [];
    request.on('data', (chunk) => chunks.push(chunk));
    request.on('end', () => {
      const actualBody = Buffer.concat(chunks).toString('utf8');
      const expectedRequest = expected[requestCount];
      if (expectedRequest === undefined
          || request.method !== expectedRequest.method
          || request.url !== expectedRequest.url
          || actualBody !== expectedRequest.body
          || request.headers['x-clickhouse-user'] !== 'tester'
          || request.headers['x-clickhouse-key'] !== 'secret'
          || !(request.headers['content-type'] ?? '').startsWith('text/plain')) {
        serverError = new Error(`Unexpected ClickHouse migration request ${requestCount + 1}: ${request.method} ${request.url}; body=${JSON.stringify(actualBody)} expected=${JSON.stringify(expectedRequest?.body)}`);
        response.writeHead(500, { 'Content-Type': 'text/plain' });
        response.end('unexpected request');
        return;
      }
      requestCount++;
      response.writeHead(200, { 'Content-Type': 'application/json' });
      response.end(expectedRequest.response);
    });
  });
  await new Promise((resolve, reject) => {
    server.once('error', reject);
    server.listen(0, '127.0.0.1', resolve);
  });
  const port = server.address().port;
  const file = 'D/Ch/ClickHouse_migration.integration.goose';
  console.log(`Goose integration run: ${file}`);
  let status = 1;
  try {
    const child = spawn(goose, ['run', file], {
      cwd: root,
      env: { ...process.env, GOTRO_CLICKHOUSE_HTTP_TEST_PORT: String(port) },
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
  if (status !== 0 || requestCount !== expected.length || serverError !== null) {
    if (requestCount !== expected.length) console.error(`Expected ${expected.length} ClickHouse migration requests, got ${requestCount}`);
    if (serverError !== null) console.error(`Unexpected ClickHouse migration request: ${serverError.message}`);
    process.exitCode = status || 1;
  }
}

async function runClickHouseHttpPoolIntegration() {
  const sockets = new Set();
  const socketIds = new WeakMap();
  const closedSockets = new Set();
  let nextSocketId = 1;
  let active = 0;
  let maxActive = 0;
  let requestCount = 0;
  let serverError = null;
  const server = httpServer.createServer((request, response) => {
    let socketId = socketIds.get(request.socket);
    if (socketId === undefined) {
      socketId = nextSocketId++;
      socketIds.set(request.socket, socketId);
      sockets.add(request.socket);
      request.socket.once('close', () => closedSockets.add(socketId));
    }
    active++;
    maxActive = Math.max(maxActive, active);
    response.once('finish', () => { active--; });
    const chunks = [];
    request.on('data', (chunk) => chunks.push(chunk));
    request.on('end', () => {
      const query = Buffer.concat(chunks).toString('utf8');
      if (request.method !== 'POST' || request.url !== '/?database=analytics'
          || request.headers['x-clickhouse-user'] !== 'tester'
          || request.headers['x-clickhouse-key'] !== 'secret'
          || !(request.headers['content-type'] ?? '').startsWith('text/plain')
          || !['SELECT 42', 'SELECT http_error', 'SELECT sql_error'].includes(query)) {
        serverError = new Error(`Unexpected ClickHouse pool request: ${request.method} ${request.url}`);
        response.writeHead(500, { 'Content-Type': 'text/plain' });
        response.end('unexpected request');
        return;
      }
      requestCount++;
      const status = query === 'SELECT http_error' ? 503 : 200;
      const body = query === 'SELECT http_error' ? 'peer unavailable'
        : query === 'SELECT sql_error' ? 'Code: 62. DB::Exception: fixture SQL error'
          : '42';
      setTimeout(() => {
        response.writeHead(status, { 'Content-Type': 'text/plain' });
        response.end(body);
      }, query === 'SELECT 42' ? 100 : 0);
    });
  });
  let directory = null;
  let child = null;
  let childOutput = '';
  let closeChild = null;
  try {
    await new Promise((resolve, reject) => {
      server.once('error', reject);
      server.listen(0, '127.0.0.1', resolve);
    });
    const databasePort = server.address().port;
    const probe = net.createServer();
    await new Promise((resolve, reject) => {
      probe.once('error', reject);
      probe.listen(0, '127.0.0.1', resolve);
    });
    const httpPort = probe.address().port;
    await new Promise((resolve, reject) => probe.close((error) => error ? reject(error) : resolve()));

    const { executable, directory: buildDirectory } = buildGooseProgram(
      'D/Ch/ClickHouse_http_pool.integration.goose', 'gotro-clickhouse-http-pool-');
    directory = buildDirectory;
    console.log('Goose integration run: D/Ch/ClickHouse_http_pool.integration.goose');
    child = spawn(executable, [], {
      cwd: root,
      env: {
        ...process.env,
        GOTRO_CLICKHOUSE_POOL_DB_PORT: String(databasePort),
        GOTRO_CLICKHOUSE_POOL_HTTP_PORT: String(httpPort),
      },
      stdio: ['ignore', 'pipe', 'pipe'],
    });
    child.stdout.setEncoding('utf8');
    child.stderr.setEncoding('utf8');
    child.stdout.on('data', (chunk) => { childOutput = (childOutput + chunk).slice(-2048); });
    child.stderr.on('data', (chunk) => { childOutput = (childOutput + chunk).slice(-2048); });
    closeChild = new Promise((resolve) => child.once('close', (code, signal) => resolve({ code, signal })));

    const requestPath = (requestPath) => new Promise((resolve, reject) => {
      const request = httpServer.get({ hostname: '127.0.0.1', port: httpPort, path: requestPath, timeout: 4000 }, (response) => {
        const chunks = [];
        response.on('data', (chunk) => chunks.push(chunk));
        response.once('end', () => resolve({ status: response.statusCode, body: Buffer.concat(chunks).toString('utf8') }));
      });
      request.once('timeout', () => request.destroy(new Error('ClickHouse pool HTTP request timed out')));
      request.once('error', reject);
      request.end();
    });
    const deadline = Date.now() + 10000;
    let health = null;
    let lastError = null;
    while (Date.now() < deadline) {
      if (child.exitCode !== null || child.signalCode !== null) {
        throw new Error(`ClickHouse pool HTTP server exited before accepting requests: ${childOutput}`);
      }
      try {
        health = await requestPath('/health');
        break;
      } catch (error) {
        lastError = error;
        await new Promise((resolve) => setTimeout(resolve, 50));
      }
    }
    if (health === null || health.status !== 200 || health.body !== 'ready') {
      throw new Error(`ClickHouse pool HTTP server did not become ready: ${lastError}; ${JSON.stringify(health)}; ${childOutput}`);
    }

    const concurrent = await Promise.all([requestPath('/db'), requestPath('/db'), requestPath('/db')]);
    if (concurrent.some((response) => response.status !== 200 || response.body !== '42')) {
      throw new Error(`ClickHouse pool did not answer queued requests: ${JSON.stringify(concurrent)}; ${childOutput}`);
    }
    const httpError = await requestPath('/http-error');
    const sqlError = await requestPath('/sql-error');
    if (httpError.status !== 502 || sqlError.status !== 502) {
      throw new Error(`ClickHouse HTTP/SQL error propagation failed: ${JSON.stringify({ httpError, sqlError })}; ${childOutput}`);
    }
    if (requestCount !== 5 || maxActive !== 2 || sockets.size !== 2 || serverError !== null) {
      throw new Error(`ClickHouse pool concurrency/reuse checks failed: requests=${requestCount}, maxActive=${maxActive}, sockets=${sockets.size}, peerError=${serverError?.message ?? 'none'}`);
    }

    for (const socket of sockets) socket.destroy();
    const closeDeadline = Date.now() + 1000;
    while (closedSockets.size < sockets.size && Date.now() < closeDeadline) {
      await new Promise((resolve) => setTimeout(resolve, 10));
    }
    let recovered = 0;
    let staleFailures = 0;
    for (let attempt = 0; attempt < 4 && recovered < 2; attempt++) {
      const response = await requestPath('/db');
      if (response.status === 200 && response.body === '42') recovered++;
      else if (response.status === 502) staleFailures++;
      else throw new Error(`Unexpected result after a ClickHouse peer disconnect: ${JSON.stringify(response)}`);
    }
    if (recovered !== 2 || staleFailures > 2 || sockets.size < 3 || serverError !== null) {
      throw new Error(`ClickHouse pool did not reset and recover closed lane sessions: recovered=${recovered}, stale=${staleFailures}, sockets=${sockets.size}, peerError=${serverError?.message ?? 'none'}`);
    }

    child.kill('SIGTERM');
    const stopped = await Promise.race([
      closeChild,
      new Promise((resolve) => setTimeout(() => resolve(null), 5000)),
    ]);
    if (stopped === null) {
      child.kill('SIGKILL');
      throw new Error(`ClickHouse pool HTTP server did not stop cleanly: ${childOutput}`);
    }
    await new Promise((resolve) => setTimeout(resolve, 25));
    if (stopped.code !== 0 || closedSockets.size !== sockets.size) {
      throw new Error(`ClickHouse pool did not close every lane session: ${JSON.stringify(stopped)}, closed=${closedSockets.size}/${sockets.size}; ${childOutput}`);
    }
    console.log('Gotro Goose ClickHouse HTTP pool queue, per-lane session reuse, errors, and shutdown checks: ok');
  } finally {
    if (child && child.exitCode === null && child.signalCode === null) {
      child.kill('SIGTERM');
      const stopped = await Promise.race([
        closeChild,
        new Promise((resolve) => setTimeout(() => resolve(null), 3000)),
      ]);
      if (stopped === null) child.kill('SIGKILL');
    }
    for (const socket of sockets) socket.destroy();
    await new Promise((resolve) => server.close(resolve));
    if (directory !== null) rmSync(directory, { recursive: true, force: true });
  }
}

async function runMeiliIntegration() {
  const expected = [
    { method: 'POST', url: '/indexes/songs/search', body: '{"q":"test"}', status: 200, response: '{"hits":[{"id":1}]}' },
    { method: 'POST', url: '/indexes/songs/search', body: '{"hybrid":null,"limit":2,"q":"typed"}', status: 200, response: '{"hits":[{"id":2}]}' },
    { method: 'POST', url: '/indexes/missing/search', body: '{"q":"test"}', status: 404, response: '{"message":"index_not_found"}' },
    { method: 'POST', url: '/indexes/songs/documents', body: '[{"id":1,"name":"test"}]', status: 202, response: '{"taskUid":41,"status":"enqueued"}' },
    { method: 'GET', url: '/tasks/41', body: '', status: 200, response: '{"uid":41,"status":"processing"}' },
    { method: 'GET', url: '/tasks/41', body: '', status: 200, response: '{"uid":41,"status":"succeeded"}' },
    { method: 'POST', url: '/indexes/songs/documents', body: '[{"id":2,"name":"typed"}]', status: 202, response: '{"taskUid":42,"status":"enqueued"}' },
    { method: 'GET', url: '/tasks/42', body: '', status: 200, response: '{"uid":42,"status":"succeeded"}' },
    { method: 'POST', url: '/indexes', body: '{"uid":"fresh","primaryKey":"id"}', status: 202, response: '{"taskUid":51,"status":"enqueued"}' },
    { method: 'GET', url: '/tasks/51', body: '', status: 200, response: '{"uid":51,"status":"succeeded"}' },
    { method: 'PUT', url: '/indexes/fresh/settings/ranking-rules', body: '["words","typo"]', status: 202, response: '{"taskUid":52,"status":"enqueued"}' },
    { method: 'GET', url: '/tasks/52', body: '', status: 200, response: '{"uid":52,"status":"succeeded"}' },
  ];
  let requestCount = 0;
  let serverError = null;
  const server = httpServer.createServer((request, response) => {
    const chunks = [];
    request.on('data', (chunk) => chunks.push(chunk));
    request.on('end', () => {
      const actualBody = Buffer.concat(chunks).toString('utf8');
      const expectedRequest = expected[requestCount];
      const contentType = request.headers['content-type'] ?? '';
      if (expectedRequest === undefined
          || request.method !== expectedRequest.method
          || request.url !== expectedRequest.url
          || request.headers.authorization !== 'Bearer master-key'
          || actualBody !== expectedRequest.body
          || (actualBody.length > 0 && !contentType.startsWith('application/json'))) {
        serverError = new Error(`Unexpected Meilisearch request ${requestCount + 1}: ${request.method} ${request.url}`);
        response.writeHead(500, { 'Content-Type': 'application/json' });
        response.end('{"message":"unexpected request"}');
        return;
      }
      requestCount++;
      response.writeHead(expectedRequest.status, { 'Content-Type': 'application/json' });
      response.end(expectedRequest.response);
    });
  });
  await new Promise((resolve, reject) => {
    server.once('error', reject);
    server.listen(0, '127.0.0.1', resolve);
  });
  const port = server.address().port;
  const file = 'D/Ms/Meilisearch_integration.goose';
  console.log(`Goose integration run: ${file}`);
  let status = 1;
  try {
    const child = spawn(goose, ['run', file], {
      cwd: root,
      env: { ...process.env, GOTRO_MEILI_TEST_PORT: String(port) },
      stdio: 'inherit',
    });
    status = await new Promise((resolve, reject) => {
      child.once('error', reject);
      child.once('close', (code) => resolve(code ?? 1));
    });
  } finally {
    await new Promise((resolve) => server.close(resolve));
  }
  if (status !== 0 || requestCount !== expected.length || serverError !== null) {
    if (requestCount !== expected.length) console.error(`Expected ${expected.length} Meilisearch requests, got ${requestCount}`);
    if (serverError !== null) console.error(`Unexpected Meilisearch peer request: ${serverError.message}`);
    process.exitCode = status || 1;
  }
}

function testCertificate(service, sanIp = '127.0.0.1', sanDns = []) {
  const directory = mkdtempSync(path.join(os.tmpdir(), `gotro-${service}-tls-`));
  const keyPath = path.join(directory, 'server.key');
  const certificatePath = path.join(directory, 'server.pem');
  const subjectAltName = [`IP:${sanIp}`, ...sanDns.map((name) => `DNS:${name}`)].join(',');
  const generated = spawnSync('openssl', [
    'req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-sha256', '-days', '1',
    '-keyout', keyPath, '-out', certificatePath, '-subj', `/CN=${sanIp}`,
    '-addext', `subjectAltName=${subjectAltName}`,
  ], { encoding: 'utf8' });
  if (generated.status !== 0) {
    rmSync(directory, { recursive: true, force: true });
    throw new Error(`Could not create the temporary ${service} TLS test certificate: ${generated.error?.message ?? generated.stderr}`);
  }
  return { directory, keyPath, certificatePath };
}

async function runW2HttpServerIntegration() {
  const directory = mkdtempSync(path.join(root, 'W2', '.tmp-w2-http-'));
  const webPath = path.join(directory, 'server.goose');
  const cliPath = path.join(directory, 'cli.goose');
  const plainWebPath = path.join(directory, 'plain-date.goose');
  const executable = path.join(directory, 'server');
  const plainExecutable = path.join(directory, 'plain-date');
  const manyCapturePattern = `/api/many/${Array.from({ length: 30 }, (_, index) => `:p${index + 1}`).join('/')}`;
  const probe = net.createServer();
  let child = null;
  let closeChild = null;
  let childOutput = '';
  let failure = null;
  let port = 0;
  try {
    await new Promise((resolve, reject) => {
      probe.once('error', reject);
      probe.listen(0, '127.0.0.1', resolve);
    });
    port = probe.address().port;
    await new Promise((resolve, reject) => probe.close((error) => error ? reject(error) : resolve()));

    const generated = spawnSync(goose, ['run', 'W2/W2_server_codegen.integration.goose'], {
      cwd: root,
      env: {
        ...process.env,
        GOTRO_W2_WEB_PATH: webPath,
        GOTRO_W2_CLI_PATH: cliPath,
        GOTRO_W2_PLAIN_WEB_PATH: plainWebPath,
        GOTRO_W2_HTTP_PORT: String(port),
      },
      encoding: 'utf8',
    });
    if (generated.error) throw generated.error;
    if (generated.status !== 0) {
      throw new Error(`W2 server codegen fixture failed (${generated.status}): ${generated.stderr || generated.stdout}`);
    }
    const source = readFileSync(webPath, 'utf8');
    const singleWorkerSource = source.replace(
      `http::run(http::Config { port: ${port}, .. }, worker);`,
      `http::run(http::Config { port: ${port}, workers: 1, .. }, worker);`,
    );
    if (singleWorkerSource === source) throw new Error('generated W2 server config did not match the fixture');
    writeFileSync(webPath, `${singleWorkerSource}\nfn health_handler(req: const http::Request&, body: const u8[:], out: http::Reply, router: http::Router&) {\n    http::start(out, 200);\n    http::field(out, "Content-Type", "text/plain");\n    http::finish(out, http::NO_TYPE, "gotro-w2-ok");\n}\nfn optional_middle_handler(req: const http::Request&, body: const u8[:], out: http::Reply, router: http::Router&) {\n    http::start(out, 200);\n    http::field(out, "Content-Type", "text/plain");\n    http::finish(out, http::NO_TYPE, router.params[0].value);\n}\nfn asset_handler(req: const http::Request&, body: const u8[:], out: http::Reply, router: http::Router&) {\n    http::start(out, 200);\n    http::field(out, "Content-Type", "text/plain");\n    http::finish(out, http::NO_TYPE, router.params[0].value);\n}\nfn download_handler(req: const http::Request&, body: const u8[:], out: http::Reply, router: http::Router&) {\n    http::start(out, 200);\n    http::field(out, "Content-Type", "text/plain");\n    http::finish(out, http::NO_TYPE, router.params[0].value);\n}\n`);
    writeFileSync(webPath, `${readFileSync(webPath, 'utf8')}fn upload_handler(req: const http::Request&, body: const u8[:], out: http::Reply, router: http::Router&, upload_file: W2::UploadedFile&) {\n    http::start(out, 200);\n    http::field(out, "Content-Type", "text/plain");\n    http::finish(out, http::NO_TYPE, str(upload_file.FileName, "|", upload_file.Mime, "|", str(upload_file.Size), "|", upload_file.Content));\n}\n`);
    writeFileSync(webPath, `${readFileSync(webPath, 'utf8')}fn constrained_handler(req: const http::Request&, body: const u8[:], out: http::Reply, router: http::Router&) {\n    http::start(out, 200);\n    http::field(out, "Content-Type", "text/plain");\n    http::finish(out, http::NO_TYPE, router.params[0].value);\n}\nfn weight_handler(req: const http::Request&, body: const u8[:], out: http::Reply, router: http::Router&) {\n    http::start(out, 200);\n    http::field(out, "Content-Type", "text/plain");\n    http::finish(out, http::NO_TYPE, router.params[0].value);\n}\nfn optional_constrained_handler(req: const http::Request&, body: const u8[:], out: http::Reply, router: http::Router&) {\n    http::start(out, 200);\n    http::field(out, "Content-Type", "text/plain");\n    if router.params.len > 0 { http::finish(out, http::NO_TYPE, router.params[0].value); }\n    else { http::finish(out, http::NO_TYPE, "missing"); }\n}\n`);
    writeFileSync(webPath, `${readFileSync(webPath, 'utf8')}fn regex_handler(req: const http::Request&, body: const u8[:], out: http::Reply, router: http::Router&) {\n    http::start(out, 200);\n    http::field(out, "Content-Type", "text/plain");\n    http::finish(out, http::NO_TYPE, router.params[0].value);\n}\n`);

    writeFileSync(webPath, `${readFileSync(webPath, 'utf8')}fn embedded_handler(req: const http::Request&, body: const u8[:], out: http::Reply, router: http::Router&) {\n    http::start(out, 200);\n    http::field(out, "Content-Type", "text/plain");\n    if router.params.len == 2 && router.params[0].name == "from" && router.params[0].value == "LAX" && router.params[1].name == "to" && router.params[1].value == "SFO" { http::finish(out, http::NO_TYPE, "flight-ok"); }\n    else if router.params.len == 2 && router.params[0].name == "filename" && router.params[0].value == "test" && router.params[1].name == "extension" && router.params[1].value == "PDF" { http::finish(out, http::NO_TYPE, "file-ok"); }\n    else { http::finish(out, http::NO_TYPE, "bad-params"); }\n}\n`);

    writeFileSync(webPath, `${readFileSync(webPath, 'utf8')}fn multiple_wildcard_handler(req: const http::Request&, body: const u8[:], out: http::Reply, router: http::Router&) {\n    http::start(out, 200);\n    http::field(out, "Content-Type", "text/plain");\n    if router.params.len == 2 && router.params[0].name == "*1" && router.params[1].name == "*2" { http::finish(out, http::NO_TYPE, str(router.params[0].value, "|", router.params[1].value)); }\n    else { http::finish(out, http::NO_TYPE, "bad-params"); }\n}\n`);
    writeFileSync(webPath, `${readFileSync(webPath, 'utf8')}fn multiple_wildcard_dynamic_handler(req: const http::Request&, body: const u8[:], out: http::Reply, router: http::Router&) {\n    http::start(out, 200);\n    http::field(out, "Content-Type", "text/plain");\n    if router.params.len == 3 && router.params[0].name == "*1" && router.params[1].name == "*2" && router.params[2].name == "id" { http::finish(out, http::NO_TYPE, str(router.params[0].value, "|", router.params[1].value, "|", router.params[2].value)); }\n    else { http::finish(out, http::NO_TYPE, "bad-params"); }\n}\n`);
    writeFileSync(webPath, `${readFileSync(webPath, 'utf8')}fn multiple_wildcard_interleaved_handler(req: const http::Request&, body: const u8[:], out: http::Reply, router: http::Router&) {\n    http::start(out, 200);\n    http::field(out, "Content-Type", "text/plain");\n    if router.params.len == 5 && router.params[0].name == "owner" && router.params[0].value == "alice" && router.params[1].name == "*1" && router.params[1].value == "customer/" && router.params[2].name == "middle" && router.params[2].value == "7" && router.params[3].name == "*2" && router.params[3].value == "/cart" && router.params[4].name == "id" && router.params[4].value == "42" { http::finish(out, http::NO_TYPE, "alice|customer/|7|/cart|42"); }\n    else { http::finish(out, http::NO_TYPE, "bad-params"); }\n}\n`);
    writeFileSync(webPath, `${readFileSync(webPath, 'utf8')}fn multiple_wildcard_regex_interleaved_handler(req: const http::Request&, body: const u8[:], out: http::Reply, router: http::Router&) {\n    http::start(out, 200);\n    http::field(out, "Content-Type", "text/plain");\n    if router.params.len == 5 && router.params[0].name == "owner" && router.params[0].value == "alice" && router.params[1].name == "*1" && router.params[1].value == "customer/" && router.params[2].name == "middle" && router.params[2].value == "ab" && router.params[3].name == "*2" && router.params[3].value == "/cart" && router.params[4].name == "id" && router.params[4].value == "42" { http::finish(out, http::NO_TYPE, "alice|customer/|ab|/cart|42"); }\n    else { http::finish(out, http::NO_TYPE, "bad-params"); }\n}\n`);
    writeFileSync(webPath, `${readFileSync(webPath, 'utf8')}fn multiple_wildcard_regex_handler(req: const http::Request&, body: const u8[:], out: http::Reply, router: http::Router&) {\n    http::start(out, 200);\n    http::field(out, "Content-Type", "text/plain");\n    if router.params.len == 3 && router.params[2].name == "code" { http::finish(out, http::NO_TYPE, str(router.params[0].value, "|", router.params[1].value, "|", router.params[2].value)); }\n    else { http::finish(out, http::NO_TYPE, "bad-params"); }\n}\n`);
    writeFileSync(webPath, `${readFileSync(webPath, 'utf8')}fn multiple_wildcard_optional_handler(req: const http::Request&, body: const u8[:], out: http::Reply, router: http::Router&) {\n    http::start(out, 200);\n    http::field(out, "Content-Type", "text/plain");\n    if router.params.len == 2 { http::finish(out, http::NO_TYPE, str(router.params[0].value, "|", router.params[1].value, "|missing")); }\n    else if router.params.len == 3 { http::finish(out, http::NO_TYPE, str(router.params[0].value, "|", router.params[1].value, "|", router.params[2].value)); }\n    else { http::finish(out, http::NO_TYPE, "bad-params"); }\n}\n`);

    writeFileSync(webPath, `${readFileSync(webPath, 'utf8')}fn embedded_constrained_handler(req: const http::Request&, body: const u8[:], out: http::Reply, router: http::Router&) {\n    http::start(out, 200);\n    http::field(out, "Content-Type", "text/plain");\n    if router.params.len == 2 && router.params[0].name == "from" && router.params[1].name == "to" { http::finish(out, http::NO_TYPE, str(router.params[0].value, "-", router.params[1].value)); }\n    else { http::finish(out, http::NO_TYPE, "bad-params"); }\n}\n`);

    writeFileSync(webPath, `${readFileSync(webPath, 'utf8')}fn many_capture_handler(req: const http::Request&, body: const u8[:], out: http::Reply, router: http::Router&) {\n    http::start(out, 200);\n    http::field(out, "Content-Type", "text/plain");\n    http::finish(out, http::NO_TYPE, w2_route_param(req, "GET", "${manyCapturePattern}", "p30"));\n}\n`);
    const built = spawnSync(goose, ['build', '-o', executable, webPath], {
      cwd: root,
      encoding: 'utf8',
    });
    if (built.error) throw built.error;
    if (built.status !== 0) {
      const buildOutput = `${built.stderr || ''}\n${built.stdout || ''}`;
      if (buildOutput.includes('cannot find -luring')) {
        console.log('Gotro Goose generated W2 HTTP server test: skipped (liburing development library is missing)');
        return;
      }
      throw new Error(`generated W2 server build failed (${built.status}): ${buildOutput}`);
    }

    const plainSource = readFileSync(plainWebPath, 'utf8');
    if (!plainSource.includes('import W2 from "..";') || !plainSource.includes('W2::RouteDateTimeConstraintMatches(data, value)')) {
      throw new Error('generated no-upload W2 route omitted the shared date validator import');
    }
    writeFileSync(plainWebPath, `${plainSource}\nfn plain_date_handler(req: const http::Request&, body: const u8[:], out: http::Reply, router: http::Router&) {\n    http::start(out, 200);\n    http::field(out, "Content-Type", "text/plain");\n    http::finish(out, http::NO_TYPE, "plain");\n}\n`);
    const plainBuilt = spawnSync(goose, ['build', '-o', plainExecutable, plainWebPath], {
      cwd: root,
      encoding: 'utf8',
    });
    if (plainBuilt.error) throw plainBuilt.error;
    if (plainBuilt.status !== 0) {
      throw new Error(`generated W2 no-upload server build failed (${plainBuilt.status}): ${plainBuilt.stderr || plainBuilt.stdout}`);
    }

    const file = 'W2/generated server (temporary)';
    console.log(`Goose integration run: ${file}`);
    child = spawn(executable, [], {
      cwd: root,
      stdio: ['ignore', 'pipe', 'pipe'],
    });
    child.stdout.setEncoding('utf8');
    child.stderr.setEncoding('utf8');
    child.stdout.on('data', (chunk) => { childOutput = (childOutput + chunk).slice(-2048); });
    child.stderr.on('data', (chunk) => { childOutput = (childOutput + chunk).slice(-2048); });
    closeChild = new Promise((resolve) => child.once('close', (code, signal) => resolve({ code, signal })));

    const requestPath = (requestPath) => new Promise((resolve, reject) => {
      const request = httpServer.get({ hostname: '127.0.0.1', port, path: requestPath, timeout: 500 }, (response) => {
        const chunks = [];
        response.on('data', (chunk) => chunks.push(chunk));
        response.once('end', () => resolve({
          status: response.statusCode,
          contentType: response.headers['content-type'],
          body: Buffer.concat(chunks).toString('utf8'),
        }));
      });
      request.once('timeout', () => request.destroy(new Error('W2 HTTP smoke request timed out')));
      request.once('error', reject);
    });
    const requestUpload = (body, contentType) => new Promise((resolve, reject) => {
      const request = httpServer.request({
        hostname: '127.0.0.1', port, path: '/API/UPLOAD', method: 'POST',
        headers: { 'content-type': contentType, 'content-length': body.length }, timeout: 500,
      }, (response) => {
        const chunks = [];
        response.on('data', (chunk) => chunks.push(chunk));
        response.once('end', () => resolve({
          status: response.statusCode,
          contentType: response.headers['content-type'],
          body: Buffer.concat(chunks).toString('utf8'),
        }));
      });
      request.once('timeout', () => request.destroy(new Error('W2 upload smoke request timed out')));
      request.once('error', reject);
      request.end(body);
    });
    const deadline = Date.now() + 10000;
    let response = null;
    let lastError = null;
    while (Date.now() < deadline) {
      if (child.exitCode !== null || child.signalCode !== null) {
        throw new Error(`generated W2 server exited before accepting a request: ${childOutput}`);
      }
      try {
        response = await requestPath('/API/HEALTH/');
        break;
      } catch (error) {
        lastError = error;
        await new Promise((resolve) => setTimeout(resolve, 50));
      }
    }
    if (response === null) throw new Error(`generated W2 server did not start: ${lastError}; ${childOutput}`);
    if (response.status !== 200 || response.contentType !== 'text/plain' || response.body !== 'gotro-w2-ok') {
      throw new Error(`generated W2 route returned an unexpected response: ${JSON.stringify(response)}`);
    }
    const uploadBoundary = 'gotro-w2-boundary';
    const uploadBody = Buffer.from([
      `--${uploadBoundary}\r\n`,
      'Content-Disposition: form-data; name="comment"\r\n\r\n',
      'ignore this field\r\n',
      `--${uploadBoundary}\r\n`,
      'Content-Disposition: form-data; name="rawFile"; filename="note.txt"\r\n',
      'Content-Type: text/plain\r\n\r\n',
      'hello upload\r\n',
      `--${uploadBoundary}--\r\n`,
    ].join(''));
    const uploadResponse = await requestUpload(uploadBody, `multipart/form-data; boundary=${uploadBoundary}`);
    if (uploadResponse.status !== 200 || uploadResponse.body !== 'note.txt|text/plain|12|hello upload') {
      throw new Error(`generated W2 upload route did not pass the parsed file to its handler: ${JSON.stringify(uploadResponse)}`);
    }
    const missingUploadBody = Buffer.from([
      `--${uploadBoundary}\r\n`,
      'Content-Disposition: form-data; name="otherFile"; filename="other.txt"\r\n',
      'Content-Type: text/plain\r\n\r\n',
      'other file\r\n',
      `--${uploadBoundary}--\r\n`,
    ].join(''));
    const missingUploadResponse = await requestUpload(missingUploadBody, `multipart/form-data; boundary=${uploadBoundary}`);
    if (missingUploadResponse.status !== 400 || missingUploadResponse.body !== 'invalid multipart upload') {
      throw new Error(`generated W2 upload route did not reject a missing file field: ${JSON.stringify(missingUploadResponse)}`);
    }
    const wrongTypeResponse = await requestUpload(uploadBody, 'application/octet-stream');
    if (wrongTypeResponse.status !== 400 || wrongTypeResponse.body !== 'invalid multipart upload') {
      throw new Error(`generated W2 upload route did not reject a non-multipart request: ${JSON.stringify(wrongTypeResponse)}`);
    }
    const captureValues = Array.from({ length: 30 }, (_, index) => String(index + 1)).join('/');
    const manyCapturesResponse = await requestPath(`/API/MANY/${captureValues}`);
    if (manyCapturesResponse.status !== 200 || manyCapturesResponse.body !== '30') {
      throw new Error('generated W2 route did not expose the thirtieth Fiber capture: ' + JSON.stringify(manyCapturesResponse));
    }
    const overCaptureValues = Array.from({ length: 31 }, (_, index) => String(index + 1)).join('/');
    const overCapturesResponse = await requestPath(`/API/TOO-MANY/${overCaptureValues}`);
    if (overCapturesResponse.status === 200) {
      throw new Error('generated W2 route accepted more than Fiber’s 30 captures');
    }
    const inlineWildcardResponse = await requestPath('/API/INLINEfreshBAR');
    if (inlineWildcardResponse.status !== 200 || inlineWildcardResponse.body !== 'fresh') {
      throw new Error(`generated W2 inline wildcard did not preserve its capture: ${JSON.stringify(inlineWildcardResponse)}`);
    }
    const inlineWildcardEmptyResponse = await requestPath('/API/INLINEBAR');
    if (inlineWildcardEmptyResponse.status !== 200 || inlineWildcardEmptyResponse.body !== '') {
      throw new Error(`generated W2 optional inline wildcard rejected an empty capture: ${JSON.stringify(inlineWildcardEmptyResponse)}`);
    }
    const inlineRequiredWildcardResponse = await requestPath('/API/REQUIREDFreshBAR');
    if (inlineRequiredWildcardResponse.status !== 200 || inlineRequiredWildcardResponse.body !== 'Fresh') {
      throw new Error(`generated W2 required inline wildcard did not preserve its capture: ${JSON.stringify(inlineRequiredWildcardResponse)}`);
    }
    const emptyRequiredInlineWildcardResponse = await requestPath('/API/REQUIREDBAR');
    if (emptyRequiredInlineWildcardResponse.status === 200) {
      throw new Error(`generated W2 required inline wildcard accepted an empty capture: ${JSON.stringify(emptyRequiredInlineWildcardResponse)}`);
    }
    const multipleInlineWildcardResponse = await requestPath('/API/abbbcdefffg');
    if (multipleInlineWildcardResponse.status !== 200 || multipleInlineWildcardResponse.body !== 'bbb|fff') {
      throw new Error(`generated W2 multiple inline wildcards did not preserve greedy captures: ${JSON.stringify(multipleInlineWildcardResponse)}`);
    }
    const multipleSegmentWildcardResponse = await requestPath('/API/customer/v1/cart/proxy');
    if (multipleSegmentWildcardResponse.status !== 200 || multipleSegmentWildcardResponse.body !== 'customer/|/cart') {
      throw new Error(`generated W2 multiple segment wildcards did not preserve captures: ${JSON.stringify(multipleSegmentWildcardResponse)}`);
    }
    const multipleWildcardOptionalResponse = await requestPath('/API/customer/v1/cart/optional');
    if (multipleWildcardOptionalResponse.status !== 200 || multipleWildcardOptionalResponse.body !== 'customer/|/cart|missing') {
      throw new Error(`generated W2 multiple wildcard route did not omit an optional constrained suffix parameter: ${JSON.stringify(multipleWildcardOptionalResponse)}`);
    }
    const multipleWildcardOptionalValueResponse = await requestPath('/API/customer/v1/cart/optional/42');
    if (multipleWildcardOptionalValueResponse.status !== 200 || multipleWildcardOptionalValueResponse.body !== 'customer/|/cart|42') {
      throw new Error(`generated W2 multiple wildcard route did not capture an optional constrained suffix parameter: ${JSON.stringify(multipleWildcardOptionalValueResponse)}`);
    }
    const multipleWildcardOptionalInvalidResponse = await requestPath('/API/customer/v1/cart/optional/not-an-int');
    if (multipleWildcardOptionalInvalidResponse.status === 200) {
      throw new Error('generated W2 multiple wildcard route accepted an invalid optional constrained suffix parameter');
    }
    const multipleWildcardDynamicResponse = await requestPath('/API/customer/v1/cart/proxy/42');
    if (multipleWildcardDynamicResponse.status !== 200 || multipleWildcardDynamicResponse.body !== 'customer/|/cart|42') {
      throw new Error(`generated W2 multiple wildcards with a constrained parameter suffix did not preserve captures: ${JSON.stringify(multipleWildcardDynamicResponse)}`);
    }
    const invalidMultipleWildcardDynamicResponse = await requestPath('/API/customer/v1/cart/proxy/not-an-int');
    if (invalidMultipleWildcardDynamicResponse.status === 200) {
      throw new Error('generated W2 multiple wildcard route accepted an invalid constrained suffix parameter');
    }
    const multipleWildcardInterleavedResponse = await requestPath('/API/alice/customer/v1/7/fixed/cart/proxy/42');
    if (multipleWildcardInterleavedResponse.status !== 200 || multipleWildcardInterleavedResponse.body !== 'alice|customer/|7|/cart|42') {
      throw new Error(`generated W2 multiple wildcards with parameters before and between captures did not preserve their order: ${JSON.stringify(multipleWildcardInterleavedResponse)}`);
    }
    const invalidMultipleWildcardInterleavedResponse = await requestPath('/API/alice/customer/v1/not-an-int/fixed/cart/proxy/42');
    if (invalidMultipleWildcardInterleavedResponse.status === 200 && invalidMultipleWildcardInterleavedResponse.body === 'bad-params') {
      throw new Error('generated W2 multiple wildcard route accepted an invalid constrained parameter between captures');
    }
    const multipleWildcardRegexInterleavedResponse = await requestPath('/API/alice/customer/v1/ab/fixed/cart/proxy/42');
    if (multipleWildcardRegexInterleavedResponse.status !== 200 || multipleWildcardRegexInterleavedResponse.body !== 'alice|customer/|ab|/cart|42') {
      throw new Error(`generated W2 multiple wildcards did not ignore regex quantifiers while matching an interleaved constrained parameter: ${JSON.stringify(multipleWildcardRegexInterleavedResponse)}`);
    }
    const multipleWildcardRegexResponse = await requestPath('/API/customer/v1/cart/proxy/ab');
    if (multipleWildcardRegexResponse.status !== 200 || multipleWildcardRegexResponse.body !== 'customer/|/cart|ab') {
      throw new Error(`generated W2 multiple wildcard route did not match with Fiber's lowercased regex pattern: ${JSON.stringify(multipleWildcardRegexResponse)}`);
    }
    const multipleEmptyWildcardResponse = await requestPath('/API/v1/proxy');
    if (multipleEmptyWildcardResponse.status !== 200 || multipleEmptyWildcardResponse.body !== '|') {
      throw new Error(`generated W2 multiple optional wildcards rejected empty captures: ${JSON.stringify(multipleEmptyWildcardResponse)}`);
    }
    const embeddedFlightResponse = await requestPath('/API/FLIGHTS/LAX-SFO');
    if (embeddedFlightResponse.status !== 200 || embeddedFlightResponse.body !== 'flight-ok') {
      throw new Error(`generated W2 embedded flight parameters were not split: ${JSON.stringify(embeddedFlightResponse)}`);
    }
    const embeddedFilenameResponse = await requestPath('/API/FILES/test.PDF');
    if (embeddedFilenameResponse.status !== 200 || embeddedFilenameResponse.body !== 'file-ok') {
      throw new Error(`generated W2 embedded filename parameters were not split: ${JSON.stringify(embeddedFilenameResponse)}`);
    }
    const embeddedConstrainedResponse = await requestPath('/API/FLIGHT-IDS/123-456');
    if (embeddedConstrainedResponse.status !== 200 || embeddedConstrainedResponse.body !== '123-456') {
      throw new Error(`generated W2 embedded constrained parameters were not split: ${JSON.stringify(embeddedConstrainedResponse)}`);
    }
    const embeddedOptionalEmptyResponse = await requestPath('/API/FLIGHT-OPTIONAL-IDS/123-');
    if (embeddedOptionalEmptyResponse.status !== 200 || embeddedOptionalEmptyResponse.body !== '123-') {
      throw new Error(`generated W2 optional embedded parameter was not restored as empty: ${JSON.stringify(embeddedOptionalEmptyResponse)}`);
    }
    const embeddedOptionalInvalidResponse = await requestPath('/API/FLIGHT-OPTIONAL-IDS/123-nope');
    if (embeddedOptionalInvalidResponse.status === 200) {
      throw new Error(`generated W2 optional embedded parameter accepted an invalid constraint: ${JSON.stringify(embeddedOptionalInvalidResponse)}`);
    }
    for (const invalidEmbeddedConstrainedPath of ['/API/FLIGHT-IDS/LAX-456', '/API/FLIGHT-IDS/123-99']) {
      const invalidEmbeddedConstrainedResponse = await requestPath(invalidEmbeddedConstrainedPath);
      if (invalidEmbeddedConstrainedResponse.status === 200) {
        throw new Error(`generated W2 embedded constrained route accepted an invalid value: ${JSON.stringify(invalidEmbeddedConstrainedResponse)}`);
      }
    }
    const embeddedRegexResponse = await requestPath('/API/FLIGHT-CODES/lax-sfo');
    if (embeddedRegexResponse.status !== 200 || embeddedRegexResponse.body !== 'lax-sfo') {
      throw new Error(`generated W2 embedded regex parameters were not split: ${JSON.stringify(embeddedRegexResponse)}`);
    }
    const invalidEmbeddedRegexResponse = await requestPath('/API/FLIGHT-CODES/lax-123');
    if (invalidEmbeddedRegexResponse.status === 200) {
      throw new Error(`generated W2 embedded regex route accepted an invalid value: ${JSON.stringify(invalidEmbeddedRegexResponse)}`);
    }
    const constrainedResponse = await requestPath('/API/CONSTRAINED/42');
    if (constrainedResponse.status !== 200 || constrainedResponse.body !== '42') {
      throw new Error(`generated W2 constrained route returned an unexpected response: ${JSON.stringify(constrainedResponse)}`);
    }
    const relativePathResponse = await requestPath('/API/RELATIVE/42');
    if (relativePathResponse.status !== 200 || relativePathResponse.body !== '42') {
      throw new Error(`generated W2 route without a leading slash returned an unexpected response: ${JSON.stringify(relativePathResponse)}`);
    }
    const invalidConstrainedResponse = await requestPath('/API/CONSTRAINED/nope');
    if (invalidConstrainedResponse.status === 200) {
      throw new Error(`generated W2 constrained route accepted an invalid int: ${JSON.stringify(invalidConstrainedResponse)}`);
    }
    const spacedRangeConstraintResponse = await requestPath('/API/RANGE-ARGUMENTS/2');
    if (spacedRangeConstraintResponse.status === 200) {
      throw new Error(`generated W2 range constraint trimmed an argument space unlike Fiber: ${JSON.stringify(spacedRangeConstraintResponse)}`);
    }
    const extraLengthArgumentResponse = await requestPath('/API/LENGTH-ARGUMENTS/ab');
    if (extraLengthArgumentResponse.status !== 200 || extraLengthArgumentResponse.body !== 'ab') {
      throw new Error(`generated W2 length constraint did not use Fiber's first bound argument: ${JSON.stringify(extraLengthArgumentResponse)}`);
    }
    const spacedConstraintNameResponse = await requestPath('/API/CONSTRAINT-SPACE/2');
    if (spacedConstraintNameResponse.status !== 200 || spacedConstraintNameResponse.body !== '2') {
      throw new Error(`generated W2 route constraint name was whitespace-normalized unlike Fiber: ${JSON.stringify(spacedConstraintNameResponse)}`);
    }
    const regexResponse = await requestPath('/API/CODES/ab123');
    if (regexResponse.status !== 200 || regexResponse.body !== 'ab123') {
      throw new Error(`generated W2 regex route returned an unexpected response: ${JSON.stringify(regexResponse)}`);
    }
    const upperCaseSensitiveRegexResponse = await requestPath('/API/CODES/AB123');
    if (upperCaseSensitiveRegexResponse.status === 200) {
      throw new Error('generated W2 regex route did not mirror Fiber lowercasing the registered regex pattern');
    }
    for (const invalidRegexPath of ['/API/CODES/xab123', '/API/CODES/ab123x']) {
      const invalidRegexResponse = await requestPath(invalidRegexPath);
      if (invalidRegexResponse.status === 200) {
        throw new Error(`generated W2 regex route accepted an invalid value: ${JSON.stringify(invalidRegexResponse)}`);
      }
    }
    const caseInsensitiveRegexResponse = await requestPath('/API/REGEX-INSENSITIVE/AbC');
    if (caseInsensitiveRegexResponse.status !== 200 || caseInsensitiveRegexResponse.body !== 'AbC') {
      throw new Error(`generated W2 case-insensitive regex route returned an unexpected response: ${JSON.stringify(caseInsensitiveRegexResponse)}`);
    }
    for (const value of ['Ab', 'CD']) {
      const inlineFlagAlternativeResponse = await requestPath(`/API/REGEX-INLINE-ALTERNATIVES/${value}`);
      if (inlineFlagAlternativeResponse.status !== 200 || inlineFlagAlternativeResponse.body !== value) {
        throw new Error(`generated W2 inline-flag regex alternative ${value} returned an unexpected response: ${JSON.stringify(inlineFlagAlternativeResponse)}`);
      }
    }
    for (const [valuePath, expected] of [['ab123', 'ab123'], ['123cd', '123cd']]) {
      const anchoredAlternativeResponse = await requestPath(`/API/REGEX-ALTERNATIVES/${valuePath}`);
      if (anchoredAlternativeResponse.status !== 200 || anchoredAlternativeResponse.body !== expected) {
        throw new Error(`generated W2 anchored-alternative regex route failed: ${JSON.stringify(anchoredAlternativeResponse)}`);
      }
    }
    for (const invalidRegexPath of ['/API/REGEX-ALTERNATIVES/xab123x', '/API/REGEX-ALTERNATIVES/123cdx']) {
      const invalidRegexResponse = await requestPath(invalidRegexPath);
      if (invalidRegexResponse.status === 200) {
        throw new Error(`generated W2 anchored-alternative regex accepted an invalid value: ${JSON.stringify(invalidRegexResponse)}`);
      }
    }
    const escapedRegexDelimitersResponse = await requestPath('/API/SYMBOLS/a>;b');
    if (escapedRegexDelimitersResponse.status !== 200 || escapedRegexDelimitersResponse.body !== 'a>;b') {
      throw new Error('generated W2 regex route mishandled escaped constraint delimiters: ' + JSON.stringify(escapedRegexDelimitersResponse));
    }
    for (const [path, accepted] of [['/API/WORDS/-foo-', true], ['/API/WORDS/xfoo', false], ['/API/WORDS/foo1', false], ['/API/WORDS/xfoo-foo', true]]) {
      const boundaryResponse = await requestPath(path);
      if ((boundaryResponse.status === 200) !== accepted) {
        throw new Error(`generated W2 ASCII word-boundary regex returned an unexpected result for ${path}: ${JSON.stringify(boundaryResponse)}`);
      }
    }
    for (const [path, accepted] of [['/API/WORDS-INTERNAL/foo-bar', true], ['/API/WORDS-INTERNAL/foobar', false], ['/API/WORDS-INTERNAL/xfoo-bar', true]]) {
      const boundaryResponse = await requestPath(path);
      if ((boundaryResponse.status === 200) !== accepted) {
        throw new Error(`generated W2 internal ASCII word-boundary regex returned an unexpected result for ${path}: ${JSON.stringify(boundaryResponse)}`);
      }
    }
    for (const [path, accepted] of [['/API/WORDS-GROUP/foo-bar', true], ['/API/WORDS-GROUP/foobar', false]]) {
      const boundaryResponse = await requestPath(path);
      if ((boundaryResponse.status === 200) !== accepted) {
        throw new Error(`generated W2 grouped ASCII word-boundary regex returned an unexpected result for ${path}: ${JSON.stringify(boundaryResponse)}`);
      }
    }
    const boundaryBacktrackResponse = await requestPath('/API/WORDS-INTERNAL-BACKTRACK/foo-bar');
    if (boundaryBacktrackResponse.status !== 200 || boundaryBacktrackResponse.body !== 'foo-bar') {
      throw new Error(`generated W2 internal ASCII word-boundary regex did not backtrack correctly: ${JSON.stringify(boundaryBacktrackResponse)}`);
    }
    for (const [path, expected] of [['/API/WORDS-LAZY/aa-', 'aa-'], ['/API/WORDS-INTERNAL-LAZY/aa-b', 'aa-b']]) {
      const lazyBoundaryResponse = await requestPath(path);
      if (lazyBoundaryResponse.status !== 200 || lazyBoundaryResponse.body !== expected) {
        throw new Error(`generated W2 lazy ASCII word-boundary regex returned an unexpected response for ${path}: ${JSON.stringify(lazyBoundaryResponse)}`);
      }
    }
    const datetimeResponse = await requestPath('/API/DATES/2005-11-01');
    if (datetimeResponse.status !== 200 || datetimeResponse.body !== '2005-11-01') {
      throw new Error(`generated W2 datetime route returned an unexpected response: ${JSON.stringify(datetimeResponse)}`);
    }
    const invalidDatetimeResponse = await requestPath('/API/DATES/2023-02-29');
    if (invalidDatetimeResponse.status === 200) {
      throw new Error(`generated W2 datetime route accepted an invalid date: ${JSON.stringify(invalidDatetimeResponse)}`);
    }
    const compactDatetimeResponse = await requestPath('/API/DATES/COMPACT/20240229');
    if (compactDatetimeResponse.status !== 200 || compactDatetimeResponse.body !== '20240229') {
      throw new Error(`generated W2 compact datetime route failed: ${JSON.stringify(compactDatetimeResponse)}`);
    }
    const invalidCompactDatetimeResponse = await requestPath('/API/DATES/COMPACT/20230229');
    if (invalidCompactDatetimeResponse.status === 200) {
      throw new Error(`generated W2 compact datetime route accepted an invalid date: ${JSON.stringify(invalidCompactDatetimeResponse)}`);
    }
    const dayFirstDatetimeResponse = await requestPath('/API/DATES/DAY-FIRST/29-02-2024');
    if (dayFirstDatetimeResponse.status !== 200 || dayFirstDatetimeResponse.body !== '29-02-2024') {
      throw new Error(`generated W2 day-first datetime route failed: ${JSON.stringify(dayFirstDatetimeResponse)}`);
    }
    const invalidDayFirstDatetimeResponse = await requestPath('/API/DATES/DAY-FIRST/29-02-2023');
    if (invalidDayFirstDatetimeResponse.status === 200) {
      throw new Error(`generated W2 day-first datetime route accepted an invalid date: ${JSON.stringify(invalidDayFirstDatetimeResponse)}`);
    }
    const monthNameDatetimeResponse = await requestPath('/API/DATES/MONTH/Feb29,2024');
    if (monthNameDatetimeResponse.status !== 200 || monthNameDatetimeResponse.body !== 'Feb29,2024') {
      throw new Error(`generated W2 month-name datetime route failed: ${JSON.stringify(monthNameDatetimeResponse)}`);
    }
    const invalidMonthNameDatetimeResponse = await requestPath('/API/DATES/MONTH/Feb30,2024');
    if (invalidMonthNameDatetimeResponse.status === 200) {
      throw new Error(`generated W2 month-name datetime route accepted an invalid date: ${JSON.stringify(invalidMonthNameDatetimeResponse)}`);
    }
    const timestampResponse = await requestPath('/API/TIMESTAMPS/2024-02-29T12:30:05+05:30');
    if (timestampResponse.status !== 200 || timestampResponse.body !== '2024-02-29T12:30:05+05:30') {
      throw new Error(`generated W2 RFC3339 datetime route failed: ${JSON.stringify(timestampResponse)}`);
    }
    const invalidTimestampResponse = await requestPath('/API/TIMESTAMPS/2024-02-29T25:30:05+05:30');
    if (invalidTimestampResponse.status === 200) {
      throw new Error(`generated W2 RFC3339 datetime route accepted an invalid hour: ${JSON.stringify(invalidTimestampResponse)}`);
    }
    const floatResponse = await requestPath('/API/WEIGHTS/-1.25e3');
    if (floatResponse.status !== 200 || floatResponse.body !== '-1.25e3') {
      throw new Error(`generated W2 float-constrained route returned an unexpected response: ${JSON.stringify(floatResponse)}`);
    }
    const infinityResponse = await requestPath('/API/WEIGHTS/-iNfInItY');
    if (infinityResponse.status !== 200 || infinityResponse.body !== '-iNfInItY') {
      throw new Error(`generated W2 special float route returned an unexpected response: ${JSON.stringify(infinityResponse)}`);
    }
    const floatOverflowResponse = await requestPath('/API/WEIGHTS/1e999');
    if (floatOverflowResponse.status === 200) {
      throw new Error(`generated W2 float-constrained route accepted an overflow: ${JSON.stringify(floatOverflowResponse)}`);
    }
    const floatUnderflowResponse = await requestPath('/API/WEIGHTS/1e-999');
    if (floatUnderflowResponse.status !== 200 || floatUnderflowResponse.body !== '1e-999') {
      throw new Error(`generated W2 float-constrained route rejected a valid underflow: ${JSON.stringify(floatUnderflowResponse)}`);
    }
    const optionalIntMissingResponse = await requestPath('/API/OPTIONAL-INT');
    if (optionalIntMissingResponse.status !== 200 || optionalIntMissingResponse.body !== 'missing') {
      throw new Error(`generated W2 omitted constrained parameter returned an unexpected response: ${JSON.stringify(optionalIntMissingResponse)}`);
    }
    const optionalIntPresentResponse = await requestPath('/API/OPTIONAL-INT/42');
    if (optionalIntPresentResponse.status !== 200 || optionalIntPresentResponse.body !== '42') {
      throw new Error(`generated W2 optional constrained parameter returned an unexpected response: ${JSON.stringify(optionalIntPresentResponse)}`);
    }
    const alphaResponse = await requestPath('/API/LETTERS/Abc');
    if (alphaResponse.status !== 200 || alphaResponse.body !== 'Abc') {
      throw new Error('generated W2 alpha constraint rejected ASCII letters: ' + JSON.stringify(alphaResponse));
    }
    const unicodeAlphaResponse = await requestPath('/API/LETTERS/%F0%90%90%80%E6%9D%B1%E4%BA%AC');
    if (unicodeAlphaResponse.status === 200) {
      throw new Error('generated W2 alpha constraint accepted percent-escaped letters unlike Fiber: ' + JSON.stringify(unicodeAlphaResponse));
    }
    const nonletterAlphaResponse = await requestPath('/API/LETTERS/Abc123');
    if (nonletterAlphaResponse.status === 200) {
      throw new Error('generated W2 alpha constraint accepted digits');
    }
    const combiningAlphaResponse = await requestPath('/API/LETTERS/%41%CC%81');
    if (combiningAlphaResponse.status === 200) {
      throw new Error('generated W2 alpha constraint accepted a combining mark');
    }
    const invalidUtf8AlphaResponse = await requestPath('/API/LETTERS/%FF');
    if (invalidUtf8AlphaResponse.status === 200) {
      throw new Error('generated W2 alpha constraint accepted invalid UTF-8');
    }
    for (const value of ['1', 't', 'T', 'TRUE', 'True', '0', 'f', 'F', 'FALSE', 'False']) {
      const boolResponse = await requestPath(`/API/BOOLEANS/${value}`);
      if (boolResponse.status !== 200 || boolResponse.body !== value) {
        throw new Error(`generated W2 bool constraint rejected strconv.ParseBool value ${value}: ${JSON.stringify(boolResponse)}`);
      }
    }
    for (const value of ['yes', '2']) {
      const invalidBoolResponse = await requestPath(`/API/BOOLEANS/${value}`);
      if (invalidBoolResponse.status === 200) {
        throw new Error(`generated W2 bool constraint accepted invalid value ${value}`);
      }
    }
    const guidResponse = await requestPath('/API/guids/550e8400-e29b-41d4-a716-446655440000');
    if (guidResponse.status !== 200 || guidResponse.body !== '550e8400-e29b-41d4-a716-446655440000') {
      throw new Error(`generated W2 GUID constraint returned an unexpected response: ${JSON.stringify(guidResponse)}`);
    }
    const uppercaseGuidResponse = await requestPath('/API/guids/550E8400-E29B-41D4-A716-446655440000');
    if (uppercaseGuidResponse.status !== 200 || uppercaseGuidResponse.body !== '550E8400-E29B-41D4-A716-446655440000') {
      throw new Error(`generated W2 uppercase GUID constraint returned an unexpected response: ${JSON.stringify(uppercaseGuidResponse)}`);
    }
    const rawGuidResponse = await requestPath('/API/guids/550e8400e29b41d4a716446655440000');
    if (rawGuidResponse.status !== 200 || rawGuidResponse.body !== '550e8400e29b41d4a716446655440000') {
      throw new Error(`generated W2 raw GUID constraint returned an unexpected response: ${JSON.stringify(rawGuidResponse)}`);
    }
    const urnGuidResponse = await requestPath('/API/guids/urn:uuid:550e8400-e29b-41d4-a716-446655440000');
    if (urnGuidResponse.status !== 200 || urnGuidResponse.body !== 'urn:uuid:550e8400-e29b-41d4-a716-446655440000') {
      throw new Error(`generated W2 URN GUID constraint returned an unexpected response: ${JSON.stringify(urnGuidResponse)}`);
    }
    const upperUrnGuidResponse = await requestPath('/API/guids/URN:UUID:550e8400-e29b-41d4-a716-446655440000');
    if (upperUrnGuidResponse.status !== 200 || upperUrnGuidResponse.body !== 'URN:UUID:550e8400-e29b-41d4-a716-446655440000') {
      throw new Error('generated W2 uppercase URN GUID constraint returned an unexpected response');
    }
    const wrappedGuidResponse = await requestPath('/API/guids/x550e8400-e29b-41d4-a716-446655440000y');
    if (wrappedGuidResponse.status !== 200 || wrappedGuidResponse.body !== 'x550e8400-e29b-41d4-a716-446655440000y') {
      throw new Error('generated W2 wrapped GUID constraint returned an unexpected response');
    }
    const invalidGuidResponse = await requestPath('/API/guids/550e8400-e29b-41d4-a716-44665544000z');
    if (invalidGuidResponse.status === 200) {
      throw new Error(`generated W2 GUID constraint accepted an invalid UUID: ${JSON.stringify(invalidGuidResponse)}`);
    }
    for (const optionalPath of ['/API/OPTIONAL/', '/API/OPTIONAL/42']) {
      const optionalResponse = await requestPath(optionalPath);
      if (optionalResponse.status !== 200 || optionalResponse.body !== 'gotro-w2-ok') {
        throw new Error(`generated W2 optional route ${optionalPath} returned an unexpected response: ${JSON.stringify(optionalResponse)}`);
      }
    }
    const optionalMiddleResponse = await requestPath('/API/MIDDLE//POSTS');
    if (optionalMiddleResponse.status !== 200 || optionalMiddleResponse.body !== '') {
      throw new Error(`generated W2 middle-optional route returned an unexpected response: ${JSON.stringify(optionalMiddleResponse)}`);
    }
    const optionalMiddleValueResponse = await requestPath('/API/MIDDLE/42/POSTS');
    if (optionalMiddleValueResponse.status !== 200 || optionalMiddleValueResponse.body !== '42') {
      throw new Error(`generated W2 middle-optional value returned an unexpected response: ${JSON.stringify(optionalMiddleValueResponse)}`);
    }
    const collapsedOptionalMiddleResponse = await requestPath('/API/MIDDLE/POSTS');
    if (collapsedOptionalMiddleResponse.status === 200) {
      throw new Error('generated W2 middle-optional route incorrectly accepted a collapsed empty parameter');
    }
    const wildcardResponse = await requestPath('/API/ASSETS/images/logo.svg');
    if (wildcardResponse.status !== 200 || wildcardResponse.body !== 'images/logo.svg') {
      throw new Error(`generated W2 wildcard route returned an unexpected response: ${JSON.stringify(wildcardResponse)}`);
    }
    const wildcardSuffixResponse = await requestPath('/API/THUMBS/images/logo.svg/thumbnail');
    if (wildcardSuffixResponse.status !== 200 || wildcardSuffixResponse.body !== 'images/logo.svg') {
      throw new Error(`generated W2 wildcard suffix route returned an unexpected response: ${JSON.stringify(wildcardSuffixResponse)}`);
    }
    const wildcardWrongSuffixResponse = await requestPath('/API/THUMBS/images/logo.svg/icon');
    if (wildcardWrongSuffixResponse.status === 200) {
      throw new Error('generated W2 wildcard suffix route accepted a different trailing segment');
    }
    const wildcardParameterSuffixResponse = await requestPath('/API/FILES/images/logo.svg/42/thumbnail');
    if (wildcardParameterSuffixResponse.status !== 200 || wildcardParameterSuffixResponse.body !== 'images/logo.svg') {
      throw new Error(`generated W2 wildcard parameter suffix route returned an unexpected response: ${JSON.stringify(wildcardParameterSuffixResponse)}`);
    }
    const invalidWildcardParameterSuffixResponse = await requestPath('/API/FILES/images/logo.svg/not-an-int/thumbnail');
    if (invalidWildcardParameterSuffixResponse.status === 200) {
      throw new Error('generated W2 wildcard parameter suffix route accepted an invalid constrained value');
    }
    const plusSuffixResponse = await requestPath('/API/PACKAGE/releases/app.JSON');
    if (plusSuffixResponse.status !== 200 || plusSuffixResponse.body !== 'releases/app') {
      throw new Error(`generated W2 plus-wildcard literal suffix route returned an unexpected response: ${JSON.stringify(plusSuffixResponse)}`);
    }
    const plusSuffixWrongResponse = await requestPath('/API/PACKAGE/releases/app.txt');
    if (plusSuffixWrongResponse.status === 200) {
      throw new Error('generated W2 plus-wildcard literal suffix route accepted a different extension');
    }
    const plusSuffixEmptyResponse = await requestPath('/API/PACKAGE/.json');
    if (plusSuffixEmptyResponse.status === 200) {
      throw new Error('generated W2 plus-wildcard literal suffix route accepted an empty capture');
    }
    const starSuffixEmptyResponse = await requestPath('/API/OPTIONAL-PACKAGE/.JSON');
    if (starSuffixEmptyResponse.status !== 200 || starSuffixEmptyResponse.body !== '') {
      throw new Error(`generated W2 optional-star literal suffix route returned an unexpected response: ${JSON.stringify(starSuffixEmptyResponse)}`);
    }
    const starSuffixValueResponse = await requestPath('/API/OPTIONAL-PACKAGE/releases/app.JSON');
    if (starSuffixValueResponse.status !== 200 || starSuffixValueResponse.body !== 'releases/app') {
      throw new Error(`generated W2 star-wildcard literal suffix capture returned an unexpected response: ${JSON.stringify(starSuffixValueResponse)}`);
    }
    const plusResponse = await requestPath('/API/DOWNLOAD/archive/backup.tar');
    if (plusResponse.status !== 200 || plusResponse.body !== 'archive/backup.tar') {
      throw new Error(`generated W2 required wildcard route returned an unexpected response: ${JSON.stringify(plusResponse)}`);
    }
    const emptyPlusResponse = await requestPath('/API/DOWNLOAD/');
    if (emptyPlusResponse.status === 200) {
      throw new Error('generated W2 required wildcard route incorrectly accepted an empty capture');
    }
  } catch (error) {
    failure = error;
  } finally {
    if (probe.listening) await new Promise((resolve) => probe.close(resolve));
    let closed = null;
    if (child && child.exitCode === null && child.signalCode === null) {
      child.kill('SIGTERM');
      let shutdownTimer;
      closed = await Promise.race([closeChild, new Promise((resolve) => {
        shutdownTimer = setTimeout(() => resolve(null), 2000);
      })]);
      clearTimeout(shutdownTimer);
      if (closed === null) {
        child.kill('SIGKILL');
        closed = await closeChild;
      }
    } else if (closeChild) {
      closed = await closeChild;
    }
    if (child && closed && closed.signal === 'SIGKILL') failure ??= new Error(`generated W2 server required SIGKILL: ${childOutput}`);
    if (child && closed && closed.code !== 0 && closed.signal !== 'SIGTERM') {
      failure ??= new Error(`generated W2 server exited unexpectedly (${closed.code}, ${closed.signal}): ${childOutput}`);
    }
    rmSync(directory, { recursive: true, force: true });
  }
  if (failure) throw failure;
  console.log('Gotro Goose generated W2 HTTP server test: ok');
}

async function runW2HttpClientIntegration() {
  const requests = [];
  const serverErrors = [];
  const tlsRows = readFileSync(path.join(root, 'W2/testdata/net_http_client_tls.tsv'), 'utf8')
    .split('\n')
    .filter((line) => line.length > 0 && !line.startsWith('#'))
    .map((line) => line.split('|'));
  const idnaRows = readFileSync(path.join(root, 'W2/testdata/net_http_idna.tsv'), 'utf8')
    .split('\n')
    .filter((line) => line.length > 0 && !line.startsWith('#'))
    .map((line) => line.split('|'));
  const hostSanitizationRows = readFileSync(path.join(root, 'W2/testdata/net_http_client_host_sanitization.tsv'), 'utf8')
    .split('\n')
    .filter((line) => line.length > 0 && !line.startsWith('#'))
    .map((line) => line.split('|'));
  const gzipRows = readFileSync(path.join(root, 'W2/testdata/net_http_client_gzip.tsv'), 'utf8')
    .split('\n')
    .filter((line) => line.length > 0 && !line.startsWith('#'))
    .map((line) => line.split('|'));
  const proxyRows = readFileSync(path.join(root, 'W2/testdata/net_http_client_proxy.tsv'), 'utf8')
    .split('\n')
    .filter((line) => line.length > 0 && !line.startsWith('#'))
    .map((line) => line.split('|'));
  const proxyConnectRows = readFileSync(path.join(root, 'W2/testdata/net_http_client_proxy_connect.tsv'), 'utf8')
    .split('\n')
    .filter((line) => line.length > 0 && !line.startsWith('#'))
    .map((line) => line.split('|'));
  const proxyConnectResponseRows = readFileSync(path.join(root, 'W2/testdata/net_http_client_proxy_connect_response.tsv'), 'utf8')
    .split('\n')
    .filter((line) => line.length > 0 && !line.startsWith('#'))
    .map((line) => line.split('|'));
  const proxyConnectHeaderLimitRows = readFileSync(path.join(root, 'W2/testdata/net_http_client_proxy_connect_header_limit.tsv'), 'utf8')
    .split('\n')
    .filter((line) => line.length > 0 && !line.startsWith('#'))
    .map((line) => line.split('|'));
  const proxyConnectTimeoutRows = readFileSync(path.join(root, 'W2/testdata/net_http_client_proxy_connect_timeout.tsv'), 'utf8')
    .split('\n')
    .filter((line) => line.length > 0 && !line.startsWith('#'))
    .map((line) => line.split('|'));
  const proxyAuthRows = readFileSync(path.join(root, 'W2/testdata/net_http_client_proxy_url_credentials.tsv'), 'utf8')
    .split('\n')
    .filter((line) => line.length > 0 && !line.startsWith('#'))
    .map((line) => line.split('|'));
  const proxyAuthConnectRows = proxyAuthRows.filter((fields) => fields[0] === 'https');
  const urlAuthRows = readFileSync(path.join(root, 'W2/testdata/net_http_client_url_userinfo_authorization.tsv'), 'utf8')
    .split('\n')
    .filter((line) => line.length > 0 && !line.startsWith('#'))
    .map((line) => line.split('|'));
  const noLocationRows = readFileSync(path.join(root, 'W2/testdata/net_http_client_redirect_no_location.tsv'), 'utf8')
    .split('\n')
    .filter((line) => line.length > 0 && !line.startsWith('#'))
    .map((line) => line.split('|'));
  const idnaRequests = [];
  const hostSanitizationRequests = [];
  const gzipRequests = [];
  const proxyRequests = [];
  const tlsProxyRequests = [];
  const proxyConnectRequests = [];
  const proxyConnectResponseRequests = [];
  const proxyConnectHeaderLimitRequests = [];
  const proxyConnectHeaderLimitClosures = [];
  const proxyConnectTimeoutRequests = [];
  const proxyConnectTimeoutClosures = [];
  const proxyAuthRequests = [];
  const proxyAuthConnectRequests = [];
  const proxyAuthTargetRequests = [];
  const urlAuthRequests = [];
  const noLocationRequests = [];
  const tlsProxyConnectRequests = [];
  const nestedTLSProxyConnectRequests = [];
  const nestedTLSProxyTargetRequests = [];
  const nestedTLSProxyTimers = new Set();
  const proxyConnectSockets = new Set();
  const gzipLimitRequests = [];
  const timeoutRows = readFileSync(path.join(root, 'W2/testdata/net_http_client_timeout.tsv'), 'utf8')
    .split('\n')
    .filter((line) => line.length > 0 && !line.startsWith('#'))
    .map((line) => line.split('|'));
  const clientTimeoutBudgetRows = readFileSync(path.join(root, 'W2/testdata/net_http_client_timeout_budget.tsv'), 'utf8')
    .split('\n')
    .filter((line) => line.length > 0 && !line.startsWith('#'))
    .map((line) => line.split('|'));
  const clientTimeoutOptionRows = readFileSync(path.join(root, 'W2/testdata/net_http_client_timeout_options.tsv'), 'utf8')
    .split('\n')
    .filter((line) => line.length > 0 && !line.startsWith('#'))
    .map((line) => line.split('|'));
  const responseHeaderTimeoutRows = readFileSync(path.join(root, 'W2/testdata/net_http_response_header_timeout.tsv'), 'utf8')
    .split('\n')
    .filter((line) => line.length > 0 && !line.startsWith('#'))
    .map((line) => line.split('|'));
  const responseHeaderTimeoutFixtures = new Map(responseHeaderTimeoutRows.map((fields) => [
    `/response-header-timeout/${fields[0]}`, fields,
  ]));
  const expectContinueRows = readFileSync(path.join(root, 'W2/testdata/net_http_client_expect_continue.tsv'), 'utf8')
    .split('\n')
    .filter((line) => line.length > 0 && !line.startsWith('#'))
    .map((line) => line.split('|'));
  const expectContinueRequests = [];
  const expectContinueErrors = [];
  const expectContinueSockets = new Set();
  const responseSequenceRows = readFileSync(path.join(root, 'W2/testdata/net_http_client_response_sequences.tsv'), 'utf8')
    .split('\n')
    .filter((line) => line.length > 0 && !line.startsWith('#'))
    .map((line) => line.split('|'));
  const expandResponseSequence = (raw) => {
    if (raw === '@header-476') {
      return `HTTP/1.1 204 No Content\r\nX-Pad: ${'a'.repeat(476)}\r\n\r\n`;
    }
    if (raw === '@header-477') {
      return `HTTP/1.1 204 No Content\r\nX-Pad: ${'a'.repeat(477)}\r\n\r\n`;
    }
    if (raw === '@header-1048576') {
      return `HTTP/1.1 204 No Content\r\nX-Pad: ${'a'.repeat(1 << 20)}\r\n\r\n`;
    }
    if (raw === '@six-1xx') {
      const interim = Array.from({ length: 6 }, () =>
        `HTTP/1.1 123 Interim\r\nX-Pad: ${'a'.repeat(80)}\r\n\r\n`).join('');
      return `${interim}HTTP/1.1 204 No Content\r\n\r\n`;
    }
    if (raw === '@ten-1xx-large') {
      const interim = Array.from({ length: 10 }, () =>
        `HTTP/1.1 123 Interim\r\nX-Header: ${'a'.repeat(100)}\r\n\r\n`).join('');
      return `${interim}HTTP/1.1 204 No Content\r\n\r\n`;
    }
    return raw.replaceAll('<CRLF>', '\r\n');
  };
  const responseSequenceResponses = new Map(responseSequenceRows.map((fields) => [fields[0], expandResponseSequence(fields[3])]));
  const responseSequenceRequests = [];
  const responseSequenceErrors = [];
  const responseSequenceSockets = new Set();
  const timeoutFixtures = new Map(timeoutRows.map((fields) => [`/timeout-${fields[1] === 'headers' ? 'headers' : 'body'}`, fields]));
  const tlsCertificate = testCertificate('w2-http-client', '127.0.0.1', [
    'xn--c1ae0ajs.xn--c1aw', 'xn--bcher-kva.example', 'example.com',
  ]);
  const tlsRequests = [];
  const explicitRefererDowngradeTLSRequests = [];
  const tlsServerNameOverrideRequests = [];
  const tlsIdnaRequests = [];
  const tlsIdnaErrors = [];
  const pendingResponseTimers = new Set();
  const sequenceRows = readFileSync(path.join(root, 'W2/testdata/net_http_client_redirect_sequence.tsv'), 'utf8')
    .split('\n')
    .filter((line) => line.length > 0 && !line.startsWith('#'))
    .map((line) => line.split('|'));
  const sequenceFixtures = new Map(sequenceRows.map((fields) => [fields[0], fields]));
  const sensitiveHeaderValues = {
    authorization: 'Bearer fixture',
    'www-authenticate': 'Basic realm="fixture"',
    cookie: 'session=fixture',
    cookie2: '$Version="1"',
    'proxy-authorization': 'Basic cHJveHk6Zml4dHVyZQ==',
    'proxy-authenticate': 'Basic realm="proxy-fixture"',
  };
  const hasSensitiveFixture = (headers) => Object.entries(sensitiveHeaderValues).every(([name, value]) => headers[name] === value);
  const hasAnySensitiveHeader = (headers) => Object.keys(sensitiveHeaderValues).some((name) => headers[name] !== undefined);
  const rawRequestHeaderValues = (request, name) => {
    const values = [];
    for (let index = 0; index + 1 < request.rawHeaders.length; index += 2) {
      if (request.rawHeaders[index].toLowerCase() === name.toLowerCase()) values.push(request.rawHeaders[index + 1]);
    }
    return values;
  };
  const gzipPayloads = (kind) => {
    const plain = Buffer.from('gzip parity payload 0123456789');
    const compress = (input) => gzipSync(input, { mtime: 0 });
    if (kind === 'plain') return { wire: plain, decoded: plain };
    if (kind === 'gzip') return { wire: compress(plain), decoded: plain };
    if (kind === 'members') {
      const first = Buffer.from('first-member-');
      const second = Buffer.from('second-member');
      return { wire: Buffer.concat([compress(first), compress(second)]), decoded: Buffer.concat([first, second]) };
    }
    if (kind === 'nested') {
      const inner = compress(plain);
      return { wire: compress(inner), decoded: inner };
    }
    if (kind === 'short') return { wire: Buffer.from([0x1f, 0x8b]), decoded: Buffer.alloc(0) };
    if (kind === 'bad-crc') {
      const wire = Buffer.from(compress(plain));
      wire[wire.length - 8] ^= 0xff;
      return { wire, decoded: Buffer.alloc(0) };
    }
    throw new Error(`unknown gzip fixture payload kind ${kind}`);
  };
  let port = 0;
  let tlsPort = 0;
  let tlsHandshakePort = 0;
  let responseSequencePort = 0;
  let expectContinuePort = 0;
  let redirectBodyRemotePort = null;
  let closeRequestSocket = null;
  let closeResponseSocket = null;
  let closeIdleSocket = null;
  let headChunkedSocket = null;
  let emptyBodyReuseSocket = null;
  let noContentReuseSocket = null;
  let fixedReuseSocket = null;
  let chunkedReuseSocket = null;
  const server = httpServer.createServer((request, response) => {
    const chunks = [];
    request.on('data', (chunk) => chunks.push(chunk));
    request.once('end', () => {
      const body = Buffer.concat(chunks).toString('utf8');
      const parsed = new URL(request.url ?? '/', 'http://127.0.0.1');
      const record = {
        url: parsed.pathname + parsed.search, method: request.method, headers: request.headers,
        trailers: request.trailers, body, remotePort: request.socket.remotePort,
      };
      requests.push(record);
      try {
        if (parsed.hostname === 'origin.test') {
          const fields = proxyRows.find((row) => row[1] === 'http' && row[3] === request.url);
          const credentialFields = proxyAuthRows.find((row) => row[0] === 'http' && row[4] === parsed.pathname);
          if (credentialFields) {
            if (request.method !== credentialFields[3] || request.headers.host !== 'origin.test' ||
                request.headers['proxy-authorization'] !== credentialFields[5] || body !== '') {
              throw new Error(`credentialed HTTP proxy request = ${request.method} ${request.url} Host=${request.headers.host} Proxy-Authorization=${request.headers['proxy-authorization'] ?? '@none'}`);
            }
            proxyAuthRequests.push(record);
            response.end(credentialFields[7]);
            return;
          }
          if (!fields || request.method !== fields[2] || request.headers.host !== new URL(fields[3]).host ||
              (request.headers['proxy-authorization'] ?? '@none') !== fields[5] || body !== (fields[4] === '-' ? '' : fields[4])) {
            throw new Error(`proxy request = ${request.method} ${request.url} Host=${request.headers.host} Proxy-Authorization=${request.headers['proxy-authorization'] ?? '@none'} body=${JSON.stringify(body)}`);
          }
          proxyRequests.push(record);
          response.end(fields[6]);
          return;
        }
        const urlAuthStart = urlAuthRows.find((row) => row[1] === 'http' && row[4] === parsed.pathname);
        const urlAuthFinal = urlAuthRows.find((row) => row[1] === 'http' && row[11] !== '@none' && row[11] === parsed.pathname);
        const urlAuthFields = urlAuthStart ?? urlAuthFinal;
        if (urlAuthFields) {
          const isFinal = !urlAuthStart;
          const wantHost = `${isFinal && urlAuthFields[8] !== 'same' ? urlAuthFields[8] : 'auth.test'}:${port}`;
          const wantAuthorization = isFinal || urlAuthFields[6] === '@none' || urlAuthFields[6] === '@empty'
            ? (isFinal ? (urlAuthFields[12] === '@none' ? undefined : urlAuthFields[12]) : urlAuthFields[5])
            : urlAuthFields[6];
          const wantPath = isFinal ? urlAuthFields[11] : urlAuthFields[4];
          if (request.method !== 'GET' || request.url !== wantPath || request.headers.host !== wantHost ||
              request.headers.authorization !== (wantAuthorization === '@none' ? undefined : wantAuthorization) ||
              request.headers['proxy-authorization'] !== undefined || body !== '') {
            throw new Error(`URL userinfo request ${urlAuthFields[0]} = ${request.method} ${request.url} Host=${request.headers.host} Authorization=${request.headers.authorization ?? '@none'}, want ${wantHost} Authorization=${wantAuthorization ?? '@none'}`);
          }
          urlAuthRequests.push({
            case: urlAuthFields[0], path: parsed.pathname, host: request.headers.host,
            authorization: request.headers.authorization,
          });
          if (!isFinal && urlAuthFields[8] !== '@none') {
            const redirectHost = urlAuthFields[8] === 'same' ? 'auth.test' : urlAuthFields[8];
            const userinfo = urlAuthFields[9] === '@none' ? '' : `${urlAuthFields[9]}:${urlAuthFields[10]}@`;
            response.writeHead(302, { Location: `http://${userinfo}${redirectHost}:${port}${urlAuthFields[11]}` });
            response.end('url-auth-redirect');
            return;
          }
          response.end(urlAuthFields[7]);
          return;
        }
        if (parsed.pathname === '/trailers') {
          if (request.method !== 'GET' || body !== '') throw new Error(`trailer request = ${request.method} ${JSON.stringify(body)}, want GET with empty body`);
          response.writeHead(200, { 'Content-Type': 'text/plain', Trailer: 'X-Sum, X-Mode, X-Skipped' });
          response.write('trailer-');
          response.addTrailers({ 'X-Sum': 'done', 'X-Mode': 'full' });
          response.end('body');
          return;
        }
        if (parsed.pathname === '/request-trailers/valid-multiple') {
          if (request.method !== 'POST' || body !== 'payload') {
            throw new Error(`request trailer body = ${request.method} ${JSON.stringify(body)}, want POST payload`);
          }
          const declaration = request.headers.trailer ?? '';
          const declaredNames = declaration.split(',').map((name) => name.trim()).filter(Boolean);
          const values = new Map(declaredNames.map((name) => [name, []]));
          for (let index = 0; index + 1 < request.rawTrailers.length; index += 2) {
            const name = request.rawTrailers[index];
            if (!values.has(name)) throw new Error(`request sent undeclared trailer ${name}`);
            values.get(name).push(request.rawTrailers[index + 1]);
          }
          const actual = [...values.entries()]
            .sort(([left], [right]) => left < right ? -1 : left > right ? 1 : 0)
            .map(([name, fieldValues]) => `${name}#${fieldValues.length}=${fieldValues.join(',')}`)
            .join(';');
          response.end(`${body}|${declaredNames.join(',')}|${actual}`);
          return;
        }
        if (parsed.pathname === '/trailers-redirect') {
          if (request.method !== 'GET' || body !== '') throw new Error(`trailer redirect request = ${request.method} ${JSON.stringify(body)}, want GET with empty body`);
          response.writeHead(302, { Location: '/trailers', Trailer: 'X-Redirect' });
          response.write('redirecting');
          response.addTrailers({ 'X-Redirect': 'discarded' });
          response.end();
          return;
        }
        if (parsed.pathname === '/no-trailers') {
          if (request.method !== 'GET' || body !== '') throw new Error(`no-trailer request = ${request.method} ${JSON.stringify(body)}, want GET with empty body`);
          response.end('plain');
          return;
        }
        if (parsed.pathname === '/gzip/output-limit') {
          const acceptEncodingValues = rawRequestHeaderValues(request, 'Accept-Encoding');
          if (request.method !== 'GET' || acceptEncodingValues.length !== 1 || acceptEncodingValues[0] !== 'gzip') {
            throw new Error(`gzip output-limit request = ${request.method} ${JSON.stringify(acceptEncodingValues)}, want GET with gzip`);
          }
          gzipLimitRequests.push(record);
          const wire = gzipSync(Buffer.alloc(4096, 'a'), { mtime: 0 });
          response.writeHead(200, { 'Content-Type': 'text/plain', 'Content-Encoding': 'gzip', 'Content-Length': String(wire.length) });
          response.end(wire);
          return;
        }
        if (parsed.pathname.startsWith('/gzip/')) {
          const name = parsed.pathname.slice('/gzip/'.length);
          const fields = gzipRows.find((row) => row[0] === name);
          if (!fields) throw new Error(`missing gzip fixture row ${name}`);
          const acceptEncodingValues = rawRequestHeaderValues(request, 'Accept-Encoding');
          const acceptEncoding = acceptEncodingValues.length === 0
            ? '@none'
            : acceptEncodingValues.map((value) => value === '' ? '@empty' : value).join(';');
          const range = request.headers.range ?? '@none';
          if (request.method !== fields[1] || acceptEncoding !== fields[7] || range !== fields[3]) {
            throw new Error(`${name}: received ${request.method}, Accept-Encoding ${JSON.stringify(acceptEncoding)}, Range ${JSON.stringify(range)}; want ${fields[1]}, ${JSON.stringify(fields[7])}, ${JSON.stringify(fields[3])}`);
          }
          gzipRequests.push(record);
          const { wire } = gzipPayloads(fields[5]);
          const status = fields[3] === '@none' ? 200 : 206;
          const responseHeaders = { 'Content-Type': 'text/plain' };
          if (fields[4] !== '@none') responseHeaders['Content-Encoding'] = fields[4];
          if (fields[6] === 'length') responseHeaders['Content-Length'] = String(wire.length);
          else responseHeaders['Transfer-Encoding'] = 'chunked';
          response.writeHead(status, responseHeaders);
          if (request.method === 'HEAD') response.end();
          else response.end(wire);
          return;
        }
        if (parsed.pathname.startsWith('/idna/')) {
          const index = Number(parsed.pathname.slice('/idna/'.length));
          const fields = idnaRows[index];
          if (!fields || fields.length !== 3) throw new Error(`missing IDNA fixture row ${index}`);
          const wantHost = `${fields[1]}:${port}`;
          if (request.method !== 'GET' || request.headers.host !== wantHost || body !== '') {
            throw new Error(`IDNA request ${index} = ${request.method} ${request.headers.host} ${JSON.stringify(body)}, want GET ${wantHost} with empty body`);
          }
          idnaRequests.push(record);
          response.end('idna-ok');
          return;
        }
        if (parsed.pathname === '/host-sanitization') {
          const fields = hostSanitizationRows[hostSanitizationRequests.length];
          const wantHost = fields?.[2] === '@empty' ? '' : fields?.[2];
          if (!fields || request.headers.host !== wantHost || request.headers['x-evil'] !== undefined) {
            throw new Error(`sanitized Host request = ${JSON.stringify(request.headers.host)}, want ${JSON.stringify(wantHost)}, X-Evil ${JSON.stringify(request.headers['x-evil'])}`);
          }
          hostSanitizationRequests.push(record);
          response.end('host-sanitized');
          return;
        }
        if (parsed.pathname === '/head') {
          if (request.method !== 'HEAD' || body !== '') throw new Error(`HEAD request was ${request.method} with ${JSON.stringify(body)}`);
          const contentLength = parsed.searchParams.get('cl');
          response.writeHead(200, contentLength === null ? {} : { 'Content-Length': contentLength });
          response.end();
          return;
        }
        if (parsed.pathname === '/timeout-headers' || parsed.pathname === '/timeout-body') {
          const fields = timeoutFixtures.get(parsed.pathname);
          if (!fields) throw new Error(`missing timeout fixture for ${parsed.pathname}`);
          const delay = Number(fields[3]);
          if (parsed.pathname === '/timeout-headers') {
            const timer = setTimeout(() => {
              pendingResponseTimers.delete(timer);
              if (!response.destroyed) response.end('late');
            }, delay);
            pendingResponseTimers.add(timer);
            response.once('close', () => {
              clearTimeout(timer);
              pendingResponseTimers.delete(timer);
            });
            return;
          }
          response.writeHead(200, { 'Content-Length': '8' });
          response.write('part');
          response.flushHeaders();
          const timer = setTimeout(() => {
            pendingResponseTimers.delete(timer);
            if (!response.destroyed) response.end('done');
          }, delay);
          pendingResponseTimers.add(timer);
          response.once('close', () => {
            clearTimeout(timer);
            pendingResponseTimers.delete(timer);
          });
          return;
        }
        if (parsed.pathname.startsWith('/client-timeout-options/')) {
          const name = parsed.pathname.slice('/client-timeout-options/'.length);
          const caseName = parsed.searchParams.get('case') ?? name;
          const fields = clientTimeoutOptionRows.find((row) => row[0] === caseName || row[1] === parsed.pathname);
          if (!fields) throw new Error(`missing client timeout option fixture for ${parsed.pathname}`);
          const delay = Number(fields[3]);
          const schedule = (callback) => {
            const timer = setTimeout(() => {
              pendingResponseTimers.delete(timer);
              if (!response.destroyed) callback();
            }, delay);
            pendingResponseTimers.add(timer);
            response.once('close', () => {
              clearTimeout(timer);
              pendingResponseTimers.delete(timer);
            });
          };
          if (name === 'redirect-policy' || name === 'cookie-jar') {
            schedule(() => {
              if (name === 'cookie-jar') response.setHeader('Set-Cookie', 'timeout=option; Path=/');
              response.writeHead(302, { Location: `/client-timeout-options/redirect-final?case=${name}` });
              response.end('redirect');
            });
            return;
          }
          if (name === 'redirect-final') {
            if (caseName === 'cookie-jar' && request.headers.cookie !== 'timeout=option') {
              throw new Error(`timeout CookieJar redirect sent ${request.headers.cookie ?? '@none'}, want timeout=option`);
            }
            schedule(() => response.end('final'));
            return;
          }
          if (name === 'during-body') {
            response.writeHead(200, { 'Content-Length': '8' });
            response.write('part');
            response.flushHeaders();
            schedule(() => response.end('done'));
            return;
          }
          if (name === 'before-headers') {
            if (request.method !== 'POST' || body !== 'payload' ||
                (request.headers.trailer ?? '').toLowerCase() !== 'x-request-trailer' ||
                request.trailers['x-request-trailer'] !== 'request-trailer') {
              throw new Error(`timeout request trailer request = ${request.method} body=${JSON.stringify(body)} Trailer=${request.headers.trailer ?? '@none'} trailers=${JSON.stringify(request.trailers)}`);
            }
            schedule(() => response.end('late'));
            return;
          }
          if (name === 'informational') {
            response.socket.write('HTTP/1.1 103 Early Hints\r\nLink: </timeout.css>; rel=preload\r\n\r\n');
            schedule(() => response.end('late'));
            return;
          }
          throw new Error(`unknown client timeout option ${name}`);
        }
        if (parsed.pathname.startsWith('/client-timeout/')) {
          const name = parsed.pathname.slice('/client-timeout/'.length);
          const caseName = name === 'redirect-final' ? 'redirect-total' : name;
          const fields = clientTimeoutBudgetRows.find((row) => row[0] === caseName);
          if (!fields) throw new Error(`missing client timeout budget fixture for ${parsed.pathname}`);
          const delay = Number(fields[3]);
          const schedule = (callback) => {
            const timer = setTimeout(() => {
              pendingResponseTimers.delete(timer);
              if (!response.destroyed) callback();
            }, delay);
            pendingResponseTimers.add(timer);
            response.once('close', () => {
              clearTimeout(timer);
              pendingResponseTimers.delete(timer);
            });
          };
          if (name === 'before-headers') {
            schedule(() => response.end('late'));
            return;
          }
          if (name === 'during-body') {
            response.writeHead(200, { 'Content-Length': '8' });
            response.write('part');
            response.flushHeaders();
            schedule(() => response.end('done'));
            return;
          }
          if (name === 'fast-completion') {
            schedule(() => response.end('fast'));
            return;
          }
          if (name === 'redirect-total') {
            schedule(() => {
              response.writeHead(302, { Location: '/client-timeout/redirect-final' });
              response.end('redirect');
            });
            return;
          }
          if (name === 'redirect-final') {
            schedule(() => response.end('final'));
            return;
          }
          throw new Error(`unknown client timeout budget case ${name}`);
        }
        const responseHeaderTimeoutFields = responseHeaderTimeoutFixtures.get(parsed.pathname);
        if (parsed.pathname === '/response-header-timeout/redirect-final') {
          const fields = responseHeaderTimeoutFixtures.get('/response-header-timeout/redirect-chain');
          const timer = setTimeout(() => {
            pendingResponseTimers.delete(timer);
            if (!response.destroyed) response.end('redirected');
          }, Number(fields[3]));
          pendingResponseTimers.add(timer);
          response.once('close', () => {
            clearTimeout(timer);
            pendingResponseTimers.delete(timer);
          });
          return;
        }
        if (responseHeaderTimeoutFields) {
          const fields = responseHeaderTimeoutFields;
          const delay = Number(fields[3]);
          const finishLater = (bodyText) => {
            const timer = setTimeout(() => {
              pendingResponseTimers.delete(timer);
              if (!response.destroyed) response.end(bodyText);
            }, delay);
            pendingResponseTimers.add(timer);
            response.once('close', () => {
              clearTimeout(timer);
              pendingResponseTimers.delete(timer);
            });
          };
          if (fields[1] === 'fast') {
            response.end('fast');
          } else if (fields[1] === 'body') {
            response.writeHead(200, { 'Content-Length': '8' });
            response.write('part');
            response.flushHeaders();
            finishLater('done');
          } else if (fields[1] === 'informational') {
            response.socket.write('HTTP/1.1 103 Early Hints\r\nLink: </style.css>; rel=preload\r\n\r\n');
            finishLater('late');
          } else if (fields[1] === 'redirect') {
            const timer = setTimeout(() => {
              pendingResponseTimers.delete(timer);
              if (!response.destroyed) {
                response.writeHead(302, { Location: '/response-header-timeout/redirect-final' });
                response.end();
              }
            }, delay);
            pendingResponseTimers.add(timer);
            response.once('close', () => {
              clearTimeout(timer);
              pendingResponseTimers.delete(timer);
            });
          } else if (fields[1] === 'partial') {
            const socket = response.socket;
            const partialTimers = new Set();
            const writeLater = (chunk, finish = false) => {
              const timer = setTimeout(() => {
                pendingResponseTimers.delete(timer);
                partialTimers.delete(timer);
                if (socket.destroyed) return;
                if (finish) socket.end(chunk);
                else socket.write(chunk);
                if (!finish) writeLater('\r\npart', true);
              }, delay);
              partialTimers.add(timer);
              pendingResponseTimers.add(timer);
            };
            response.once('close', () => {
              for (const timer of partialTimers) {
                clearTimeout(timer);
                pendingResponseTimers.delete(timer);
              }
              partialTimers.clear();
            });
            socket.write('HTTP/1.1 200 OK\r\nContent-Length: 4\r\nX-Test:');
            writeLater(' value\r\n');
          } else if (fields[1] === 'headers') {
            finishLater('late');
          } else {
            throw new Error(`unknown response-header timeout phase ${fields[1]}`);
          }
          return;
        }
        const sequence = parsed.pathname.match(/^\/sequence\/([^/]+)$/);
        if (sequence) {
          const fields = sequenceFixtures.get(sequence[1]);
          if (!fields) throw new Error(`unknown redirect sequence ${sequence[1]}`);
          const hop = Number(parsed.searchParams.get('hop') ?? '0');
          const statuses = fields[2] === '-' ? [] : fields[2].split(',').map(Number);
          if (hop < 0 || !Number.isInteger(hop)) throw new Error(`invalid redirect sequence hop ${hop}`);
          if (hop < statuses.length) {
            const status = statuses[hop];
            if (status >= 300 && status < 400) {
              response.writeHead(status, { Location: `/sequence/${sequence[1]}?hop=${hop + 1}` });
            } else {
              response.writeHead(status);
            }
            response.end(`sequence-${sequence[1]}-${hop}`);
          } else {
            response.end(`sequence-${sequence[1]}-done`);
          }
          return;
        }
        const matrixStart = parsed.pathname.match(/^\/matrix\/([^/]+)$/);
        const matrixFinal = parsed.pathname.match(/^\/matrix-final\/([^/]+)$/);
        if (matrixStart) {
          const expectedMethod = parsed.searchParams.get('method');
          const expectedBody = parsed.searchParams.get('hasbody') === 'true' ? 'payload' : '';
          const status = Number(parsed.searchParams.get('status'));
          if (request.method !== expectedMethod || body !== expectedBody || request.headers['content-type'] !== 'application/test') {
            throw new Error(`redirect matrix initial request ${matrixStart[1]} mismatch: ${request.method}, ${JSON.stringify(body)}, ${request.headers['content-type']}`);
          }
          response.writeHead(status, { Location: `/matrix-final/${matrixStart[1]}` });
          response.end(`redirect-${matrixStart[1]}`);
        } else if (matrixFinal) {
          for (const [name, value] of Object.entries({
            'X-Seen-Method': request.method,
            'X-Seen-Body': body,
            'X-Seen-Content-Type': request.headers['content-type'] ?? '',
          })) response.setHeader(name, value);
          response.end(`final-${matrixFinal[1]}`);
        } else if (parsed.pathname === '/method-301') {
          if (request.method !== 'POST' || body !== 'payload') throw new Error(`initial 301 request was ${request.method} with ${JSON.stringify(body)}`);
          response.writeHead(301, { Location: '/final-301' });
          response.end('redirect-301');
        } else if (parsed.pathname === '/final-301') {
          for (const [name, value] of Object.entries({
            'X-Seen-Method': request.method,
            'X-Seen-Body': body,
            'X-Seen-Content-Type': request.headers['content-type'] ?? '',
            'X-Seen-Referer': request.headers.referer ?? '',
          })) response.setHeader(name, value);
          response.end('final-301');
        } else if (parsed.pathname === '/method-307') {
          if (request.method !== 'PUT' || body !== 'payload') throw new Error(`initial 307 request was ${request.method} with ${JSON.stringify(body)}`);
          response.writeHead(307, { Location: '/final-307' });
          response.end('redirect-307');
        } else if (parsed.pathname === '/final-307') {
          for (const [name, value] of Object.entries({
            'X-Seen-Method': request.method,
            'X-Seen-Body': body,
            'X-Seen-Content-Type': request.headers['content-type'] ?? '',
          })) response.setHeader(name, value);
          response.end('final-307');
        } else if (parsed.pathname === '/drop-body-start') {
          if (request.method !== 'POST' || body !== 'payload' || request.headers['content-type'] !== 'text/plain' ||
              request.headers['content-encoding'] !== 'gzip' || request.headers['content-language'] !== 'en' ||
              request.headers['content-location'] !== '/payload') {
            throw new Error(`initial body-drop request mismatch: ${request.method}, ${JSON.stringify(body)}, ${JSON.stringify({
              type: request.headers['content-type'], encoding: request.headers['content-encoding'],
              language: request.headers['content-language'], location: request.headers['content-location'],
            })}`);
          }
          response.writeHead(301, { Location: '/drop-body-middle' });
          response.end('drop-body-301');
        } else if (parsed.pathname === '/drop-body-middle') {
          if (request.method !== 'GET' || body !== '' || ['content-type', 'content-encoding', 'content-language', 'content-location'].some((name) => request.headers[name] !== undefined)) {
            throw new Error(`301 did not drop method/body headers before 307: ${request.method}, ${JSON.stringify(body)}, ${JSON.stringify(request.headers)}`);
          }
          response.writeHead(307, { Location: '/drop-body-final' });
          response.end('drop-body-307');
        } else if (parsed.pathname === '/drop-body-final') {
          if (request.method !== 'GET' || body !== '' || ['content-type', 'content-encoding', 'content-language', 'content-location'].some((name) => request.headers[name] !== undefined)) {
            throw new Error(`307 restored body headers after 301: ${request.method}, ${JSON.stringify(body)}, ${JSON.stringify(request.headers)}`);
          }
          for (const [name, value] of Object.entries({
            'X-Seen-Method': request.method,
            'X-Seen-Body': body,
            'X-Seen-Content-Type': request.headers['content-type'] ?? '',
          })) response.setHeader(name, value);
          response.end('final-drop-body');
        } else if (parsed.pathname === '/referer-start') {
          response.writeHead(302, { Location: '/referer-middle' });
          response.end('referer-start');
        } else if (parsed.pathname === '/referer-middle') {
          if (request.headers.referer !== `http://127.0.0.1:${port}/referer-start`) {
            throw new Error(`first generated Referer = ${request.headers.referer}, want prior URL`);
          }
          response.writeHead(302, { Location: '/referer-final' });
          response.end('referer-middle');
        } else if (parsed.pathname === '/referer-final' || parsed.pathname === '/explicit-referer-final' ||
                   parsed.pathname === '/explicit-referer-downgrade-final') {
          response.setHeader('X-Seen-Referer', request.headers.referer ?? '');
          response.end('referer-final');
        } else if (parsed.pathname === '/explicit-referer-start') {
          response.writeHead(302, { Location: '/explicit-referer-final' });
          response.end('explicit-referer-start');
        } else if (parsed.pathname === '/sensitive-copy-start') {
          if (!hasSensitiveFixture(request.headers)) throw new Error('initial trusted redirect did not contain all six Go-sensitive headers');
          response.writeHead(302, { Location: `http://sub.example.test:${port}/sensitive-copy-final` });
          response.end('sensitive-copy-start');
        } else if (parsed.pathname === '/sensitive-copy-final') {
          if (!hasSensitiveFixture(request.headers)) throw new Error('same-domain redirect stripped one or more sensitive headers');
          response.setHeader('X-Sensitive-Headers', 'present');
          response.end('sensitive-copy-final');
        } else if (parsed.pathname === '/sensitive-strip-start') {
          if (!hasSensitiveFixture(request.headers)) throw new Error('cross-domain redirect did not start with all six sensitive headers');
          response.writeHead(302, { Location: `http://unrelated.test:${port}/sensitive-strip-middle` });
          response.end('sensitive-strip-start');
        } else if (parsed.pathname === '/sensitive-strip-middle') {
          if (hasAnySensitiveHeader(request.headers)) throw new Error('cross-domain redirect retained a sensitive header');
          response.writeHead(302, { Location: `http://example.test:${port}/sensitive-strip-final` });
          response.end('sensitive-strip-middle');
        } else if (parsed.pathname === '/sensitive-strip-final') {
          if (hasAnySensitiveHeader(request.headers)) throw new Error('sensitive headers were restored after returning to the original host');
          response.setHeader('X-Sensitive-Headers', 'absent');
          response.end('sensitive-strip-final');
        } else if (parsed.pathname === '/cookie-jar-start') {
          if (request.headers.cookie !== 'explicit=one; explicit2=two') {
            throw new Error(`initial Cookie headers = ${request.headers.cookie}, want both explicit cookie fields`);
          }
          response.writeHead(302, { Location: '/cookie-jar-middle', 'Set-Cookie': 'session=one; Path=/' });
          response.end('cookie-jar-start');
        } else if (parsed.pathname === '/cookie-jar-middle') {
          if (request.headers.cookie !== 'explicit=one; session=one') {
            throw new Error(`first jar redirect Cookie = ${request.headers.cookie}, want Header.Get cookie and session=one`);
          }
          response.writeHead(302, {
            Location: '/cookie-jar-final',
            'Set-Cookie': ['session=two; Path=/', 'branch="two words"; Path=/', 'bad name=ignored; Path=/'],
          });
          response.end('cookie-jar-middle');
        } else if (parsed.pathname === '/cookie-jar-final') {
          const want = 'explicit=one; session=two; branch="two words"';
          if (request.headers.cookie !== want) {
            throw new Error(`second jar redirect Cookie = ${request.headers.cookie}, want ${want}`);
          }
          response.setHeader('X-Seen-Cookie', request.headers.cookie);
          response.end('cookie-jar-ok');
        } else if (parsed.pathname === '/cookie-jar-psl-start') {
          if (request.headers.host !== 'foo.bar.co.uk' || request.headers.cookie) {
            throw new Error(`PSL jar start Host/Cookie = ${request.headers.host}/${request.headers.cookie}, want foo.bar.co.uk/no cookie`);
          }
          response.writeHead(302, {
            Location: '/cookie-jar-psl-final',
            'Set-Cookie': 'blocked=bad; Domain=co.uk; Path=/',
          });
          response.end('cookie-jar-psl-start');
        } else if (parsed.pathname === '/cookie-jar-psl-final') {
          if (request.headers.host !== 'foo.bar.co.uk' || request.headers.cookie) {
            throw new Error(`PSL jar redirect Host/Cookie = ${request.headers.host}/${request.headers.cookie}, want foo.bar.co.uk/no cookie`);
          }
          response.setHeader('X-Seen-Cookie', 'absent');
          response.end('cookie-jar-psl-ok');
        } else if (parsed.pathname === '/cookie-jar-owned-start') {
          const want = 'session=old; branch="two words"';
          if (request.headers.cookie !== want) {
            throw new Error(`owned jar start Cookie = ${request.headers.cookie}, want ${want}`);
          }
          response.writeHead(302, {
            Location: '/cookie-jar-owned-middle',
            'Set-Cookie': 'session=one; Path=/',
          });
          response.end('cookie-jar-owned-start');
        } else if (parsed.pathname === '/cookie-jar-owned-middle') {
          const want = 'session=one; branch="two words"';
          if (request.headers.cookie !== want) {
            throw new Error(`owned jar middle Cookie = ${request.headers.cookie}, want ${want}`);
          }
          response.writeHead(302, {
            Location: '/cookie-jar-owned-final',
            'Set-Cookie': 'session=two; Path=/',
          });
          response.end('cookie-jar-owned-middle');
        } else if (parsed.pathname === '/cookie-jar-owned-final') {
          const want = 'session=two; branch="two words"';
          if (request.headers.cookie !== want) {
            throw new Error(`owned jar final Cookie = ${request.headers.cookie}, want ${want}`);
          }
          response.setHeader('X-Seen-Cookie', request.headers.cookie);
          response.end('cookie-jar-owned-ok');
        } else if (parsed.pathname === '/cookie-jar-override-start') {
          if (request.headers.cookie !== 'manual=old; keep=one; same="z"; same=a') {
            throw new Error(`initial explicit Cookie = ${request.headers.cookie}, want manual=old; keep=one; same="z"; same=a`);
          }
          response.writeHead(302, {
            Location: '/cookie-jar-override-middle',
            'Set-Cookie': 'manual=one; Path=/',
          });
          response.end('cookie-jar-override-start');
        } else if (parsed.pathname === '/cookie-jar-override-middle') {
          if (request.headers.cookie !== 'keep=one; same=a; same=z; manual=one') {
            throw new Error(`updated explicit Cookie = ${request.headers.cookie}, want keep=one; same=a; same=z; manual=one`);
          }
          response.writeHead(302, {
            Location: '/cookie-jar-override-final',
            'Set-Cookie': ['manual=two; Path=/', 'keep=; Max-Age=0; Path=/'],
          });
          response.end('cookie-jar-override-middle');
        } else if (parsed.pathname === '/cookie-jar-override-final') {
          if (request.headers.cookie !== 'same=a; same=z; manual=two') {
            throw new Error(`final explicit Cookie = ${request.headers.cookie}, want same=a; same=z; manual=two`);
          }
          response.setHeader('X-Seen-Cookie', request.headers.cookie);
          response.end('cookie-jar-override-ok');
        } else if (parsed.pathname === '/cookie-jar-host-start') {
          if (request.headers.host !== `cookie-a.example.test:${port}` || request.headers.cookie !== undefined) {
            throw new Error(`host-scoped first request = ${request.headers.host}, ${request.headers.cookie}`);
          }
          response.writeHead(302, {
            Location: `http://cookie-b.example.test:${port}/cookie-jar-host-middle`,
            'Set-Cookie': 'scope=alpha; Path=/',
          });
          response.end('cookie-jar-host-start');
        } else if (parsed.pathname === '/cookie-jar-host-middle') {
          if (request.headers.host !== `cookie-b.example.test:${port}` || request.headers.cookie !== undefined) {
            throw new Error(`host-scoped B request received A cookie: ${request.headers.host}, ${request.headers.cookie}`);
          }
          response.writeHead(302, {
            Location: `http://cookie-a.example.test:${port}/cookie-jar-host-return`,
            'Set-Cookie': 'scope=beta; Path=/',
          });
          response.end('cookie-jar-host-middle');
        } else if (parsed.pathname === '/cookie-jar-host-return') {
          if (request.headers.host !== `cookie-a.example.test:${port}` || request.headers.cookie !== 'scope=alpha') {
            throw new Error(`host-scoped return to A = ${request.headers.host}, ${request.headers.cookie}, want scope=alpha`);
          }
          response.writeHead(302, { Location: `http://cookie-b.example.test:${port}/cookie-jar-host-final` });
          response.end('cookie-jar-host-return');
        } else if (parsed.pathname === '/cookie-jar-host-final') {
          if (request.headers.host !== `cookie-b.example.test:${port}` || request.headers.cookie !== 'scope=beta') {
            throw new Error(`host-scoped final request to B = ${request.headers.host}, ${request.headers.cookie}, want scope=beta`);
          }
          response.setHeader('X-Seen-Cookie', request.headers.cookie);
          response.end('cookie-jar-host-ok');
        } else if (parsed.pathname === '/host-copy-start') {
          if (request.headers.host !== 'virtual.example.test' || request.headers.cookie !== undefined) {
            throw new Error(`initial custom Host/Cookie = ${request.headers.host}, ${request.headers.cookie}`);
          }
          response.writeHead(302, {
            Location: '/host-copy-middle',
            'Set-Cookie': 'host=virtual; Path=/',
          });
          response.end('host-copy-start');
        } else if (parsed.pathname === '/host-copy-middle') {
          if (request.headers.host !== 'virtual.example.test' || request.headers.cookie !== 'host=virtual') {
            throw new Error(`relative redirect custom Host/Cookie = ${request.headers.host}, ${request.headers.cookie}`);
          }
          response.writeHead(302, { Location: `http://127.0.0.1:${port}/host-copy-final` });
          response.end('host-copy-middle');
        } else if (parsed.pathname === '/host-copy-final') {
          if (request.headers.host !== `127.0.0.1:${port}` || request.headers.cookie !== undefined) {
            throw new Error(`absolute redirect Host/Cookie = ${request.headers.host}, ${request.headers.cookie}`);
          }
          response.end('host-copy-ok');
        } else if (parsed.pathname === '/redirect-body-start') {
          redirectBodyRemotePort = request.socket.remotePort;
          response.writeHead(302, { Location: '/redirect-body-final', 'Content-Length': '13' });
          response.end('redirect-body');
        } else if (parsed.pathname === '/redirect-body-final') {
          if (request.socket.remotePort !== redirectBodyRemotePort) {
            throw new Error(`redirect response body was not drained before the next hop: remote ports ${redirectBodyRemotePort} and ${request.socket.remotePort}`);
          }
          response.end('redirect-body-reused');
        } else if (parsed.pathname === '/user-agent') {
          response.end(request.headers['user-agent'] === undefined ? 'missing' : request.headers['user-agent'] === '' ? 'empty' : request.headers['user-agent']);
        } else if (parsed.pathname === '/empty-method') {
          if (request.method !== 'GET') throw new Error(`empty method was sent as ${request.method}, want GET`);
          response.end(request.method);
        } else if (parsed.pathname === '/method-check') {
          response.end(request.method);
        } else if (parsed.pathname === '/connection-close-request') {
          if (request.headers.connection !== 'close') {
            throw new Error(`request Connection header = ${request.headers.connection}, want close`);
          }
          if (request.socket === closeRequestSocket) {
            throw new Error('request Connection: close reused the previous socket');
          }
          closeRequestSocket = request.socket;
          response.end('request-close-ok');
        } else if (parsed.pathname === '/connection-close-response') {
          if (request.socket === closeResponseSocket) {
            throw new Error('response Connection: close reused the previous socket');
          }
          closeResponseSocket = request.socket;
          response.writeHead(200, { Connection: 'close' });
          response.end('response-close-ok');
        } else if (parsed.pathname === '/connection-reuse-fixed') {
          if (fixedReuseSocket !== null && request.socket !== fixedReuseSocket) {
            throw new Error('fixed-length response did not reuse its keep-alive socket');
          }
          fixedReuseSocket = request.socket;
          response.writeHead(200, { 'Content-Length': '6' });
          response.end('foobar');
        } else if (parsed.pathname === '/connection-reuse-chunked') {
          if (chunkedReuseSocket !== null && request.socket !== chunkedReuseSocket) {
            throw new Error('chunked response did not reuse its keep-alive socket');
          }
          chunkedReuseSocket = request.socket;
          response.writeHead(200, { 'Transfer-Encoding': 'chunked' });
          response.write('foo');
          response.end('bar');
        } else if (parsed.pathname === '/close-idle') {
          if (closeIdleSocket !== null && request.socket === closeIdleSocket) {
            throw new Error('CloseIdleConnections reused its previous idle socket');
          }
          closeIdleSocket = request.socket;
          response.end('close-idle-ok');
        } else if (parsed.pathname === '/head-chunked') {
          if (request.method !== 'HEAD') throw new Error(`chunked HEAD route received ${request.method}`);
          if (headChunkedSocket !== null && request.socket !== headChunkedSocket) {
            throw new Error('chunked HEAD response did not reuse its keep-alive socket');
          }
          headChunkedSocket = request.socket;
          response.writeHead(200, { 'Transfer-Encoding': 'chunked' });
          response.end();
        } else if (parsed.pathname === '/header-validity') {
          response.end('header-ok');
        } else if (parsed.pathname === '/reuse-empty') {
          if (emptyBodyReuseSocket !== null && request.socket !== emptyBodyReuseSocket) {
            throw new Error('empty response body did not reuse its keep-alive socket');
          }
          emptyBodyReuseSocket = request.socket;
          response.writeHead(200, { 'Content-Length': '0' });
          response.end();
        } else if (parsed.pathname === '/reuse-no-content') {
          if (noContentReuseSocket !== null && request.socket !== noContentReuseSocket) {
            throw new Error('204 response did not reuse its keep-alive socket');
          }
          noContentReuseSocket = request.socket;
          response.writeHead(204);
          response.end();
        } else if (parsed.pathname === '/no-location') {
          response.writeHead(302, { 'Content-Type': 'text/plain' });
          response.end('no-location');
        } else if (noLocationRows.some((fields) => fields[2] === parsed.pathname)) {
          const fields = noLocationRows.find((row) => row[2] === parsed.pathname);
          if (request.method !== 'GET' || body !== '') {
            throw new Error(`redirect-without-Location ${fields[0]} request = ${request.method} ${JSON.stringify(body)}, want empty GET`);
          }
          noLocationRequests.push({ case: fields[0], path: parsed.pathname, method: request.method, body });
          response.writeHead(Number(fields[1]), { Foo: 'Bar' });
          response.end(fields[3]);
        } else if (parsed.pathname === '/invalid-location') {
          response.writeHead(302, { Location: 'http://[' });
          response.end('invalid-location');
        } else if (parsed.pathname === '/callback-use-last') {
          response.writeHead(302, { Location: '/callback-unused-final' });
          response.end('callback-last-body');
        } else if (parsed.pathname === '/callback-reject') {
          response.writeHead(302, { Location: '/callback-reject-final' });
          response.end('callback-reject-body');
        } else if (parsed.pathname === '/callback-chain-start') {
          response.writeHead(302, { Location: '/callback-chain-middle' });
          response.end('callback-chain-hop-one');
        } else if (parsed.pathname === '/callback-chain-middle') {
          response.writeHead(302, { Location: '/callback-chain-final' });
          response.end('callback-chain-hop-two');
        } else if (parsed.pathname === '/callback-chain-final') {
          response.end('callback-final-body');
        } else if (parsed.pathname === '/callback-post-start') {
          if (request.method !== 'POST' || body !== '') throw new Error(`POST redirect callback request was ${request.method} with ${JSON.stringify(body)}`);
          response.writeHead(301, { Location: '/callback-post-final' });
          response.end('callback-post-redirect');
        } else if (parsed.pathname === '/callback-post-final') {
          if (request.method !== 'GET' || body !== '') throw new Error(`redirected POST callback request was ${request.method} with ${JSON.stringify(body)}`);
          response.end('callback-post-final-body');
        } else if (parsed.pathname === '/callback-long') {
          const hop = Number(parsed.searchParams.get('hop') ?? '0');
          if (hop < 15) {
            response.writeHead(302, { Location: `/callback-long?hop=${hop + 1}` });
            response.end('callback-long-redirect');
          } else {
            response.end('callback-long-final');
          }
        } else if (parsed.pathname === '/loop') {
          const hop = Number(parsed.searchParams.get('hop') ?? '0');
          response.writeHead(302, { Location: `/loop?hop=${hop + 1}` });
          response.end(`hop=${hop}`);
        } else {
          response.writeHead(404, { 'Content-Type': 'text/plain' });
          response.end('unexpected path');
        }
      } catch (error) {
        serverErrors.push(error instanceof Error ? error.message : String(error));
        if (!response.headersSent) response.writeHead(500, { 'Content-Type': 'text/plain' });
        response.end('integration assertion failed');
      }
    });
  });
  let plainHttpTlsErrors = 0;
  server.on('clientError', (_error, socket) => {
    plainHttpTlsErrors++;
    socket.destroy();
  });
  server.on('connect', (request, clientSocket, head) => {
    const afterStandardConnect = proxyConnectRequests.length >= proxyConnectRows.length;
    const responseIndex = proxyConnectResponseRequests.length;
    const responseCase = afterStandardConnect && responseIndex < proxyConnectResponseRows.length;
    const limitIndex = proxyConnectHeaderLimitRequests.length;
    const headerLimitCase = afterStandardConnect && !responseCase && limitIndex < proxyConnectHeaderLimitRows.length;
    const timeoutIndex = proxyConnectTimeoutRequests.length;
    const timeoutCase = afterStandardConnect && !responseCase && !headerLimitCase && timeoutIndex < proxyConnectTimeoutRows.length;
    const proxyAuthIndex = proxyAuthConnectRequests.length;
    const proxyAuthConnectCase = afterStandardConnect && !responseCase && !headerLimitCase && !timeoutCase &&
      proxyAuthIndex < proxyAuthConnectRows.length;
    const fields = proxyAuthConnectCase
      ? proxyAuthConnectRows[proxyAuthIndex]
      : timeoutCase ? proxyConnectTimeoutRows[timeoutIndex]
      : headerLimitCase ? proxyConnectHeaderLimitRows[limitIndex]
        : responseCase ? proxyConnectResponseRows[responseIndex] : proxyConnectRows[proxyConnectRequests.length];
    const expectedAuthority = fields
      ? proxyAuthConnectCase ? `127.0.0.1:${tlsPort}`
        : headerLimitCase || timeoutCase ? fields[4] : `${responseCase ? fields[6] : fields[2]}:${tlsPort}`
      : '';
    const expectedProxyAuthorization = proxyAuthConnectCase ? fields[5]
      : fields && fields[12] !== '@none' ? fields[12] : undefined;
    if (!fields || request.method !== 'CONNECT' || request.url !== expectedAuthority ||
        request.headers.host !== expectedAuthority || request.headers['proxy-authorization'] !== expectedProxyAuthorization ||
        (!responseCase && !headerLimitCase && !timeoutCase && !proxyAuthConnectCase && fields[7] !== 'none' &&
          (request.headers['user-agent'] !== fields[8] || request.headers['x-proxy-mode'] !== fields[9]))) {
      serverErrors.push(`proxy CONNECT = ${request.method} ${request.url} Host=${request.headers.host}, want CONNECT ${expectedAuthority}`);
      clientSocket.destroy();
      return;
    }
    if (headerLimitCase) {
      proxyConnectHeaderLimitRequests.push({ authority: request.url, host: request.headers.host, limit: Number(fields[1]) });
      clientSocket.on('error', () => {});
      proxyConnectSockets.add(clientSocket);
      let resolveClosed;
      proxyConnectHeaderLimitClosures.push(new Promise((resolve) => { resolveClosed = resolve; }));
      let clientClosed = false;
      const closeTimer = setTimeout(() => {
        if (!clientClosed) {
          serverErrors.push('proxy connection stayed open after CONNECT response header limit was exceeded');
          clientSocket.destroy();
        }
      }, 3000);
      const markClosed = () => {
        clientClosed = true;
        clearTimeout(closeTimer);
        proxyConnectSockets.delete(clientSocket);
        resolveClosed();
      };
      clientSocket.once('end', () => {
        markClosed();
        clientSocket.destroy();
      });
      clientSocket.once('close', markClosed);
      const infiniteHeaderBytes = Buffer.from('infinite stream of bytes'.repeat(1024));
      const writeInfiniteHeader = () => {
        while (!clientSocket.destroyed && clientSocket.writable) {
          if (!clientSocket.write(infiniteHeaderBytes)) {
            clientSocket.once('drain', writeInfiniteHeader);
            return;
          }
        }
      };
      writeInfiniteHeader();
      return;
    }
    if (timeoutCase) {
      proxyConnectTimeoutRequests.push({
        authority: request.url, host: request.headers.host, timeout: Number(fields[1]), source: fields[5],
      });
      clientSocket.on('error', () => {});
      proxyConnectSockets.add(clientSocket);
      let resolveClosed;
      proxyConnectTimeoutClosures.push(new Promise((resolve) => { resolveClosed = resolve; }));
      let clientClosed = false;
      const closeTimer = setTimeout(() => {
        if (!clientClosed) {
          serverErrors.push('proxy connection stayed open after the CONNECT request timed out');
          clientSocket.destroy();
        }
      }, 3000);
      const markClosed = () => {
        clientClosed = true;
        clearTimeout(closeTimer);
        proxyConnectSockets.delete(clientSocket);
        resolveClosed();
      };
      clientSocket.once('end', () => {
        markClosed();
        clientSocket.destroy();
      });
      clientSocket.once('close', markClosed);
      return;
    }
    if (proxyAuthConnectCase) {
      proxyAuthConnectRequests.push({
        authority: request.url, host: request.headers.host,
        proxyAuthorization: request.headers['proxy-authorization'],
      });
    }
    if (responseCase) {
      proxyConnectResponseRequests.push({ authority: request.url, host: request.headers.host, status: Number(fields[1]), header: fields[2] });
      if (fields[1] !== '200') {
        clientSocket.on('error', () => {});
        proxyConnectSockets.add(clientSocket);
        let clientClosed = false;
        const closeTimer = setTimeout(() => {
          if (!clientClosed) {
            serverErrors.push('proxy connection stayed open after CONNECT response callback error');
            clientSocket.destroy();
          }
        }, 3000);
        const markClosed = () => {
          clientClosed = true;
          clearTimeout(closeTimer);
          proxyConnectSockets.delete(clientSocket);
        };
        clientSocket.once('end', () => {
          markClosed();
          clientSocket.destroy();
        });
        clientSocket.once('close', markClosed);
        clientSocket.write(`HTTP/1.1 ${fields[1]} Forbidden\r\nX-Proxy-Response: ${fields[2]}\r\nContent-Length: 0\r\n\r\n`);
        return;
      }
    } else if (!proxyAuthConnectCase) {
      proxyConnectRequests.push({ method: request.method, authority: request.url, host: request.headers.host });
    }
    if (!responseCase && fields[5] === 'proxy-error') {
      clientSocket.end('HTTP/1.1 407 Proxy Authentication Required\r\nContent-Length: 0\r\nConnection: close\r\n\r\n');
      return;
    }
    clientSocket.on('error', () => {});
    proxyConnectSockets.add(clientSocket);
    clientSocket.once('close', () => proxyConnectSockets.delete(clientSocket));
    const targetSocket = net.connect({ host: '127.0.0.1', port: tlsPort });
    targetSocket.on('error', (error) => {
      serverErrors.push(`proxy CONNECT target socket: ${error.message}`);
      clientSocket.destroy();
    });
    proxyConnectSockets.add(targetSocket);
    targetSocket.once('close', () => proxyConnectSockets.delete(targetSocket));
    targetSocket.once('connect', () => {
      clientSocket.write(responseCase
        ? `HTTP/1.1 200 Connection Established\r\nX-Proxy-Response: ${fields[2]}\r\n\r\n`
        : 'HTTP/1.1 200 Connection Established\r\n\r\n');
      if (head.length > 0) targetSocket.write(head);
      clientSocket.pipe(targetSocket);
      targetSocket.pipe(clientSocket);
    });
  });
  const tlsServer = httpsServer.createServer({
    key: readFileSync(tlsCertificate.keyPath),
    cert: readFileSync(tlsCertificate.certificatePath),
    minVersion: 'TLSv1.3',
    maxVersion: 'TLSv1.3',
  }, (request, response) => {
    const chunks = [];
    request.on('data', (chunk) => chunks.push(chunk));
    request.once('end', () => {
      const body = Buffer.concat(chunks).toString('utf8');
      const parsed = new URL(request.url ?? '/', 'https://127.0.0.1');
      const pathname = parsed.pathname;
      if (pathname === '/proxy/nested' || pathname === '/proxy/nested-timeout' ||
          pathname === '/proxy/nested-redirect' || pathname === '/proxy/nested-final' ||
          pathname === '/proxy/nested-upload' || pathname === '/proxy/nested-environment') {
        const wantHost = pathname === '/proxy/nested-environment'
          ? `example.com:${tlsPort}` : `127.0.0.1:${tlsPort}`;
        const wantMethod = pathname === '/proxy/nested-upload' ? 'PUT' : 'GET';
        const wantBody = pathname === '/proxy/nested-upload' ? 'nested-body' : '';
        if (request.method !== wantMethod || request.headers.host !== wantHost ||
            request.headers['proxy-authorization'] !== undefined || request.headers['x-proxy-mode'] !== undefined || body !== wantBody) {
          serverErrors.push(`nested TLS target request = ${request.method} ${request.url} Host=${request.headers.host} Proxy-Authorization=${request.headers['proxy-authorization'] ?? '@none'} X-Proxy-Mode=${request.headers['x-proxy-mode'] ?? '@none'} body=${JSON.stringify(body)}`);
          response.writeHead(500, { 'Connection': 'close' });
          response.end('invalid nested TLS target request');
          return;
        }
        nestedTLSProxyTargetRequests.push({ pathname, host: request.headers.host, method: request.method, body });
        if (pathname === '/proxy/nested-redirect') {
          response.writeHead(302, {
            'Location': `https://127.0.0.1:${tlsPort}/proxy/nested-final`,
            'Connection': 'close',
          });
          response.end('nested-redirect-body');
          return;
        }
        const finish = () => {
          if (response.destroyed || response.writableEnded) return;
          response.writeHead(200, { 'Connection': 'close' });
          const body = pathname === '/proxy/nested' ? 'nested-tls-ok'
            : pathname === '/proxy/nested-final' ? 'nested-tls-redirect-ok'
              : pathname === '/proxy/nested-upload' ? 'nested-upload-ok'
                : pathname === '/proxy/nested-environment' ? 'nested-tls-environment-ok'
              : 'late-nested-tls-response';
          response.end(body);
        };
        if (pathname === '/proxy/nested-timeout') {
          const timer = setTimeout(() => {
            nestedTLSProxyTimers.delete(timer);
            finish();
          }, 1200);
          nestedTLSProxyTimers.add(timer);
        } else finish();
        return;
      }
      if (pathname === '/explicit-referer-downgrade-start') {
        const wantHost = `127.0.0.1:${tlsPort}`;
        const wantReferer = 'https://caller.example/path';
        if (request.method !== 'GET' || request.headers.host !== wantHost ||
            request.headers.referer !== wantReferer || body !== '') {
          serverErrors.push(`HTTPS explicit Referer downgrade start = ${request.method} Host=${request.headers.host} Referer=${request.headers.referer ?? '@none'} body=${JSON.stringify(body)}`);
          response.writeHead(500, { 'Connection': 'close' });
          response.end('invalid explicit Referer downgrade start');
          return;
        }
        explicitRefererDowngradeTLSRequests.push({ pathname, host: request.headers.host, referer: request.headers.referer });
        response.writeHead(302, {
          Location: `http://127.0.0.1:${port}/explicit-referer-downgrade-final`,
          Connection: 'close',
        });
        response.end('explicit-referer-downgrade-start');
        return;
      }
      const urlAuthFields = urlAuthRows.find((row) => row[1] === 'https' && row[4] === pathname);
      if (urlAuthFields) {
        const wantHost = `127.0.0.1:${tlsPort}`;
        if (request.method !== 'GET' || request.headers.host !== wantHost ||
            request.headers.authorization !== urlAuthFields[5] ||
            request.headers['proxy-authorization'] !== undefined || body !== '') {
          serverErrors.push(`HTTPS URL userinfo request ${urlAuthFields[0]} = ${request.method} ${request.url} Host=${request.headers.host} Authorization=${request.headers.authorization ?? '@none'} Proxy-Authorization=${request.headers['proxy-authorization'] ?? '@none'}`);
          response.writeHead(500, { 'Connection': 'close' });
          response.end('invalid HTTPS URL userinfo request');
          return;
        }
        urlAuthRequests.push({
          case: urlAuthFields[0], path: pathname, host: request.headers.host,
          authorization: request.headers.authorization,
        });
        response.writeHead(200, { 'Connection': 'close' });
        response.end(urlAuthFields[7]);
        return;
      }
      if (parsed.hostname === 'origin.test') {
        const fields = proxyRows.find((row) => row[1] === 'https' && row[3] === request.url);
        if (!fields || request.method !== fields[2] || request.headers.host !== new URL(fields[3]).host ||
            (request.headers['proxy-authorization'] ?? '@none') !== fields[5] || body !== (fields[4] === '-' ? '' : fields[4])) {
          const message = `HTTPS proxy request = ${request.method} ${request.url} Host=${request.headers.host} Proxy-Authorization=${request.headers['proxy-authorization'] ?? '@none'} body=${JSON.stringify(body)}`;
          serverErrors.push(message);
          response.writeHead(500, { 'Content-Type': 'text/plain' });
          response.end('invalid HTTPS proxy request');
          return;
        }
        tlsProxyRequests.push({ method: request.method, target: request.url, host: request.headers.host, body });
        response.end(fields[6]);
        return;
      }
      const credentialFields = proxyAuthRows.find((row) => row[0] === 'https' && row[4] === pathname);
      if (credentialFields) {
        const wantHost = `127.0.0.1:${tlsPort}`;
        if (request.method !== credentialFields[3] || request.headers.host !== wantHost ||
            request.headers['proxy-authorization'] !== undefined || body !== '') {
          serverErrors.push(`credentialed tunneled request = ${request.method} ${request.url} Host=${request.headers.host} Proxy-Authorization=${request.headers['proxy-authorization'] ?? '@none'}`);
          response.writeHead(500, { 'Connection': 'close' });
          response.end('invalid credentialed tunneled request');
          return;
        }
        proxyAuthTargetRequests.push({ method: request.method, pathname, host: request.headers.host });
        response.writeHead(200, { 'Connection': 'close' });
        response.end(credentialFields[7]);
        return;
      }
      if (pathname === '/proxy-connect/tls' || pathname === '/proxy-connect/redirect' || pathname === '/') {
        const fields = proxyConnectRows.find((row) => row[0] === 'trusted-ip');
        const headCase = pathname === '/';
        const redirectCase = pathname === '/proxy-connect/redirect';
        const wantHost = fields ? `${fields[2]}:${tlsPort}` : '';
        if (!fields || request.method !== (headCase ? 'HEAD' : 'GET') || request.headers.host !== wantHost ||
            request.headers['x-proxy-mode'] !== undefined || body !== '') {
          serverErrors.push(`tunneled target request = ${request.method} ${request.url} Host=${request.headers.host} body=${JSON.stringify(body)}`);
          response.writeHead(500, { 'Connection': 'close' });
          response.end('invalid tunneled request');
          return;
        }
        tlsProxyConnectRequests.push({ method: request.method, pathname, host: request.headers.host });
        if (redirectCase) {
          response.writeHead(302, { 'Location': 'https://redirect.invalid/proxy-connect/tls', 'Connection': 'close' });
          response.end('redirect-connect-body');
          return;
        }
        response.writeHead(200, { 'Connection': 'close' });
        response.end(headCase || fields[6] === '-' ? '' : fields[6]);
        return;
      }
      if (pathname.startsWith('/idna/')) {
        const index = Number(pathname.slice('/idna/'.length));
        const fields = idnaRows[index];
        const wantHost = fields ? `${fields[1]}:${tlsPort}` : '';
        const servername = request.socket.servername ?? '';
        if (!fields || request.method !== 'GET' || request.headers.host !== wantHost ||
            servername !== fields[1] || body !== '') {
          tlsIdnaErrors.push(`IDNA TLS request ${index} = ${request.method} ${request.headers.host} SNI=${servername} body=${JSON.stringify(body)}, want Host/SNI ${wantHost}/${fields?.[1] ?? '<fixture>'}`);
          response.writeHead(500, { 'Content-Type': 'text/plain' });
          response.end('invalid IDNA TLS request');
          return;
        }
        tlsIdnaRequests.push({ pathname, host: request.headers.host, servername });
        response.end('idna-tls-ok');
        return;
      }
      if (pathname === '/tls-server-name-override') {
        const servername = request.socket.servername ?? '';
        const wantHost = `some-other-host.tld:${tlsPort}`;
        if (request.method !== 'GET' || request.headers.host !== wantHost ||
            servername !== 'example.com' || body !== '') {
          serverErrors.push(`TLS server-name override request = ${request.method} Host=${request.headers.host} SNI=${servername} body=${JSON.stringify(body)}, want Host/SNI ${wantHost}/example.com`);
          response.writeHead(500, { 'Connection': 'close' });
          response.end('invalid TLS server-name override');
          return;
        }
        tlsServerNameOverrideRequests.push({ host: request.headers.host, servername });
        response.end('tls-ok');
        return;
      }
      tlsRequests.push({ method: request.method, pathname, body });
      if (request.method !== 'GET' || pathname !== '/tls' || body !== '') {
        response.writeHead(500, { 'Content-Type': 'text/plain' });
        response.end('unexpected TLS request');
        return;
      }
      response.end('tls-ok');
    });
  });
  tlsServer.on('connect', (request, clientSocket, head) => {
    const expectedAuthority = `127.0.0.1:${tlsPort}`;
    const wrongNameAuthority = `wrong-name.invalid:${tlsPort}`;
    const environmentAuthority = `example.com:${tlsPort}`;
    if ((request.url !== expectedAuthority && request.url !== wrongNameAuthority &&
         request.url !== environmentAuthority) ||
        request.headers.host !== request.url ||
        request.headers['proxy-authorization'] !== undefined) {
      serverErrors.push(`nested HTTPS proxy CONNECT = ${request.method} ${request.url} Host=${request.headers.host}`);
      clientSocket.destroy();
      return;
    }
    nestedTLSProxyConnectRequests.push({
      authority: request.url, host: request.headers.host, mode: request.headers['x-proxy-mode'] ?? '@none',
    });
    clientSocket.on('error', () => {});
    proxyConnectSockets.add(clientSocket);
    clientSocket.once('close', () => proxyConnectSockets.delete(clientSocket));
    const targetSocket = net.connect({ host: '127.0.0.1', port: tlsPort });
    targetSocket.on('error', (error) => {
      serverErrors.push(`nested HTTPS proxy target socket: ${error.message}`);
      clientSocket.destroy();
    });
    proxyConnectSockets.add(targetSocket);
    targetSocket.once('close', () => proxyConnectSockets.delete(targetSocket));
    targetSocket.once('connect', () => {
      clientSocket.write('HTTP/1.1 200 Connection Established\r\n\r\n');
      if (head.length > 0) targetSocket.write(head);
      clientSocket.pipe(targetSocket);
      targetSocket.pipe(clientSocket);
    });
  });
  tlsServer.on('tlsClientError', () => {});
  let tlsHandshakeConnections = 0;
  const tlsHandshakeSockets = new Set();
  const tlsHandshakeServer = net.createServer((socket) => {
    tlsHandshakeConnections++;
    tlsHandshakeSockets.add(socket);
    socket.once('close', () => tlsHandshakeSockets.delete(socket));
    socket.on('error', () => {});
  });
  const responseSequenceServer = net.createServer((socket) => {
    responseSequenceSockets.add(socket);
    socket.once('close', () => responseSequenceSockets.delete(socket));
    socket.on('error', () => {});
    let request = Buffer.alloc(0);
    let replied = false;
    socket.on('data', (chunk) => {
      if (replied) return;
      request = Buffer.concat([request, chunk]);
      const headerEnd = request.indexOf('\r\n\r\n');
      if (headerEnd < 0) return;
      const headerText = request.subarray(0, headerEnd).toString('latin1');
      const requestLine = headerText.split('\r\n')[0];
      const [method, target] = requestLine.split(' ');
      const name = target?.replace(/^\//, '');
      const fields = responseSequenceRows.find((row) => row[0] === name);
      if (!fields) {
        socket.destroy();
        return;
      }
      const lengthMatch = headerText.match(/\r\ncontent-length:\s*(\d+)/i);
      const requestBodyLength = lengthMatch ? Number(lengthMatch[1]) : 0;
      if (request.length < headerEnd + 4 + requestBodyLength) return;
      const body = request.subarray(headerEnd + 4, headerEnd + 4 + requestBodyLength).toString('utf8');
      const expectedBody = fields[2] === '-' ? '' : fields[2];
      const response = responseSequenceResponses.get(name);
      if (!response) {
        socket.destroy();
        return;
      }
      replied = true;
      responseSequenceRequests.push(name);
      if (method !== fields[1] || body !== expectedBody) {
        responseSequenceErrors.push(`${name}: received ${method} ${JSON.stringify(body)}, expected ${fields[1]} ${JSON.stringify(expectedBody)}`);
        socket.destroy();
        return;
      }
      if (name === 'exact-header-limit') {
        socket.write(response.slice(0, -2), 'latin1');
        setTimeout(() => socket.end(response.slice(-2), 'latin1'), 5);
      } else {
        socket.end(response, 'latin1');
      }
    });
  });

  const expectContinueServer = net.createServer((socket) => {
    expectContinueSockets.add(socket);
    socket.once('close', () => expectContinueSockets.delete(socket));
    socket.on('error', () => {});
    let incoming = Buffer.alloc(0);
    let parsed = false;
    let bodyStart = 0;
    let contentLength = 0;
    let row = null;
    let record = null;
    let startedAt = 0;
    let responseSent = false;
    const writeFinal = () => {
      if (responseSent) return;
      responseSent = true;
      const status = Number(row[2]);
      const close = row[3] === 'true' ? 'Connection: close\r\n' : '';
      socket.write(`HTTP/1.1 ${status} ${httpServer.STATUS_CODES[status]}\r\nContent-Length: 0\r\n${close}\r\n`);
    };
    socket.on('data', (chunk) => {
      incoming = Buffer.concat([incoming, chunk]);
      if (!parsed) {
        const headerEnd = incoming.indexOf('\r\n\r\n');
        if (headerEnd < 0) return;
        const headerText = incoming.subarray(0, headerEnd).toString('latin1');
        const requestLine = headerText.split('\r\n')[0];
        const [method, target] = requestLine.split(' ');
        const pathPart = new URL(target ?? '/', 'http://127.0.0.1').pathname;
        const name = pathPart.startsWith('/expect/') ? pathPart.slice('/expect/'.length) : '';
        row = expectContinueRows.find((fields) => fields[0] === name);
        if (!row) {
          expectContinueErrors.push(`unexpected Expect request ${method} ${target}`);
          socket.destroy();
          return;
        }
        const expectMatch = headerText.match(/\r\nexpect:\s*([^\r\n]+)/i);
        const lengthMatch = headerText.match(/\r\ncontent-length:\s*(\d+)/i);
        contentLength = lengthMatch ? Number(lengthMatch[1]) : 0;
        bodyStart = headerEnd + 4;
        startedAt = Date.now();
        record = { name, method, expect: expectMatch?.[1] ?? '', body: '', bodyDelayMs: null };
        expectContinueRequests.push(record);
        if (method !== 'PUT' || record.expect.toLowerCase() !== '100-continue' || contentLength !== Buffer.byteLength('request body')) {
          expectContinueErrors.push(`${name}: request headers were ${method}, Expect ${record.expect}, Content-Length ${contentLength}`);
          socket.destroy();
          return;
        }
        parsed = true;
        if (incoming.length > bodyStart) {
          expectContinueErrors.push(`${name}: body arrived before continue/final response (${incoming.length - bodyStart} bytes)`);
        }
        if (name === 'send-on-continue' || name === 'default-client-send-on-continue') {
          socket.write('HTTP/1.1 100 Continue\r\n\r\n');
        } else if (name !== 'send-after-timeout') {
          writeFinal();
          if (row[3] === 'true') socket.end();
        }
      }
      if (!parsed || !row || !record) return;
      const body = incoming.subarray(bodyStart);
      const expectedBody = row[4] === '-' ? '' : row[4];
      if (body.length > contentLength) {
        expectContinueErrors.push(`${row[0]}: received ${body.length} body bytes, expected at most ${contentLength}`);
        socket.destroy();
        return;
      }
      if (expectedBody.length === 0) {
        if (body.length > 0) expectContinueErrors.push(`${row[0]}: close response received ${body.length} body bytes`);
        return;
      }
      if (body.length < contentLength) return;
      record.body = body.subarray(0, contentLength).toString('utf8');
      record.bodyDelayMs = Date.now() - startedAt;
      const minimumDelay = Number(row[5]);
      if (record.body !== expectedBody) {
        expectContinueErrors.push(`${row[0]}: body ${JSON.stringify(record.body)}, expected ${JSON.stringify(expectedBody)}`);
      }
      if (record.bodyDelayMs < minimumDelay) {
        expectContinueErrors.push(`${row[0]}: body arrived after ${record.bodyDelayMs}ms, expected at least ${minimumDelay}ms`);
      }
      if (row[0] === 'send-on-continue' || row[0] === 'default-client-send-on-continue' || row[0] === 'send-after-timeout') writeFinal();
      socket.end();
    });
  });

  let child = null;
  let childOutput = '';
  let childClosed = null;
  let httpListening = false;
  let tlsListening = false;
  try {
    await new Promise((resolve, reject) => {
      server.once('error', reject);
      server.listen(0, '127.0.0.1', resolve);
    });
    httpListening = true;
    port = server.address().port;
    await new Promise((resolve, reject) => {
      responseSequenceServer.once('error', reject);
      responseSequenceServer.listen(0, '127.0.0.1', resolve);
    });
    responseSequencePort = responseSequenceServer.address().port;
    await new Promise((resolve, reject) => {
      expectContinueServer.once('error', reject);
      expectContinueServer.listen(0, '127.0.0.1', resolve);
    });
    expectContinuePort = expectContinueServer.address().port;
    await new Promise((resolve, reject) => {
      tlsHandshakeServer.once('error', reject);
      tlsHandshakeServer.listen(0, '127.0.0.1', resolve);
    });
    tlsHandshakePort = tlsHandshakeServer.address().port;
    await new Promise((resolve, reject) => {
      tlsServer.once('error', reject);
      tlsServer.listen(0, '127.0.0.1', resolve);
    });
    tlsListening = true;
    tlsPort = tlsServer.address().port;

    console.log('Goose integration run: W2/http/client/Redirect_integration.goose');
    child = spawn(goose, ['run', 'W2/http/client/Redirect_integration.goose'], {
      cwd: root,
      env: {
        ...process.env,
        GOTRO_W2_HTTP_CLIENT_PORT: String(port),
        GOTRO_W2_HTTP_CLIENT_TLS_HANDSHAKE_PORT: String(tlsHandshakePort),
        GOTRO_W2_HTTP_CLIENT_RESPONSE_SEQUENCE_PORT: String(responseSequencePort),
        GOTRO_W2_HTTP_CLIENT_EXPECT_CONTINUE_PORT: String(expectContinuePort),
        GOTRO_W2_HTTP_CLIENT_TLS_PORT: String(tlsPort),
        GOTRO_W2_HTTP_CLIENT_CA_PATH: tlsCertificate.certificatePath,
        HTTPS_PROXY: `https://127.0.0.1:${tlsPort}`,
        https_proxy: `https://127.0.0.1:${tlsPort}`,
        HTTP_PROXY: '',
        http_proxy: '',
        NO_PROXY: '',
        no_proxy: '',
        REQUEST_METHOD: '',
      },
      stdio: ['ignore', 'pipe', 'pipe'],
    });
    child.stdout.setEncoding('utf8');
    child.stderr.setEncoding('utf8');
    child.stdout.on('data', (chunk) => { childOutput = (childOutput + chunk).slice(-4096); });
    child.stderr.on('data', (chunk) => { childOutput = (childOutput + chunk).slice(-4096); });
    childClosed = new Promise((resolve, reject) => {
      child.once('error', reject);
      child.once('close', (code, signal) => resolve({ code, signal }));
    });
    const timeout = setTimeout(() => child.kill('SIGKILL'), 60000);
    const result = await childClosed;
    clearTimeout(timeout);
    if (result.code !== 0) throw new Error(`Goose HTTP client integration failed (${result.code}, ${result.signal}): ${childOutput}`);

    const proxyConnectClosures = [...proxyConnectHeaderLimitClosures, ...proxyConnectTimeoutClosures];
    if (proxyConnectClosures.length > 0) {
      const closed = await Promise.race([
        Promise.all(proxyConnectClosures).then(() => true),
        new Promise((resolve) => setTimeout(() => resolve(false), 3000)),
      ]);
      if (!closed) serverErrors.push('proxy connection did not close after the CONNECT limit or timeout failure');
    }

    if (serverErrors.length > 0) throw new Error(`Goose HTTP client peer assertion failed: ${serverErrors.join('; ')}`);
    if (tlsIdnaErrors.length > 0) throw new Error(`Goose IDNA TLS peer assertion failed: ${tlsIdnaErrors.join('; ')}`);
    if (tlsIdnaRequests.length !== 1 || tlsIdnaRequests[0].servername !== 'xn--c1ae0ajs.xn--c1aw') {
      throw new Error(`IDNA TLS integration requests = ${JSON.stringify(tlsIdnaRequests)}, want one Punycode SNI request`);
    }
    if (tlsServerNameOverrideRequests.length !== 1 || tlsServerNameOverrideRequests[0].host !== `some-other-host.tld:${tlsPort}` ||
        tlsServerNameOverrideRequests[0].servername !== 'example.com') {
      throw new Error(`TLS server-name override requests = ${JSON.stringify(tlsServerNameOverrideRequests)}, want URL Host some-other-host.tld and TLS name example.com`);
    }
    const explicitRefererDowngradeFinal = requests.filter((request) => request.url === '/explicit-referer-downgrade-final');
    if (explicitRefererDowngradeTLSRequests.length !== 1 || explicitRefererDowngradeFinal.length !== 1 ||
        explicitRefererDowngradeFinal[0].headers.referer !== 'https://caller.example/path') {
      throw new Error(`explicit Referer HTTPS-to-HTTP redirect = ${JSON.stringify({
        tls: explicitRefererDowngradeTLSRequests,
        final: explicitRefererDowngradeFinal.map((request) => request.headers.referer),
      })}, want explicit Referer preserved at both hops`);
    }
    if (idnaRows.length !== 5 || idnaRequests.length !== idnaRows.length) {
      throw new Error(`IDNA integration rows/requests = ${idnaRows.length}/${idnaRequests.length}, want 5/5`);
    }
    if (hostSanitizationRows.length !== 2 || hostSanitizationRequests.length !== hostSanitizationRows.length) {
      throw new Error(`Host sanitization integration rows/requests = ${hostSanitizationRows.length}/${hostSanitizationRequests.length}, want 2/2`);
    }
    const httpProxyRows = proxyRows.filter((fields) => fields[1] === 'http');
    const tlsProxyRows = proxyRows.filter((fields) => fields[1] === 'https');
    if (httpProxyRows.length !== 2 || proxyRequests.length !== httpProxyRows.length ||
        tlsProxyRows.length !== 1 || tlsProxyRequests.length !== tlsProxyRows.length) {
      throw new Error(`HTTP/HTTPS proxy integration rows/requests = ${httpProxyRows.length}/${proxyRequests.length}/${tlsProxyRows.length}/${tlsProxyRequests.length}, want 2/2/1/1`);
    }
    if (proxyAuthRows.length !== 2 || proxyAuthRequests.length !== 1 ||
        proxyAuthConnectRows.length !== 1 || proxyAuthConnectRequests.length !== 1 || proxyAuthTargetRequests.length !== 1 ||
        proxyAuthRequests[0].url !== proxyAuthRows[0][4] || proxyAuthRequests[0].headers['proxy-authorization'] !== proxyAuthRows[0][5] ||
        proxyAuthConnectRequests[0].authority !== `127.0.0.1:${tlsPort}` ||
        proxyAuthConnectRequests[0].proxyAuthorization !== proxyAuthRows[1][5] ||
        proxyAuthTargetRequests[0].pathname !== proxyAuthRows[1][4] ||
        proxyAuthTargetRequests[0].host !== `127.0.0.1:${tlsPort}`) {
      throw new Error(`proxy URL credential integration = HTTP ${JSON.stringify(proxyAuthRequests)}, CONNECT ${JSON.stringify(proxyAuthConnectRequests)}, origin ${JSON.stringify(proxyAuthTargetRequests)}, want HTTP auth, CONNECT auth, and no origin leak`);
    }
    if (urlAuthRows.length !== 9 || urlAuthRequests.length !== 13) {
      throw new Error(`URL userinfo authorization rows/requests = ${urlAuthRows.length}/${urlAuthRequests.length}, want 9 rows and 13 requests`);
    }
    for (const fields of urlAuthRows) {
      const caseRequests = urlAuthRequests.filter((request) => request.case === fields[0]);
      const redirect = fields[1] === 'http' && fields[8] !== '@none';
      const wantCount = redirect ? 2 : 1;
      const startAuth = fields[6] === '@none' || fields[6] === '@empty' ? fields[5] : fields[6];
      const wantStartHost = `${fields[1] === 'https' ? '127.0.0.1' : 'auth.test'}:${fields[1] === 'https' ? tlsPort : port}`;
      if (caseRequests.length !== wantCount || caseRequests[0].path !== fields[4] ||
          caseRequests[0].host !== wantStartHost || caseRequests[0].authorization !== startAuth) {
        throw new Error(`URL userinfo start ${fields[0]} = ${JSON.stringify(caseRequests)}, want ${wantStartHost} Authorization=${startAuth}`);
      }
      if (redirect) {
        const finalHost = `${fields[8] === 'same' ? 'auth.test' : fields[8]}:${port}`;
        const finalAuthorization = fields[12] === '@none' ? undefined : fields[12];
        if (caseRequests[1].path !== fields[11] || caseRequests[1].host !== finalHost ||
            caseRequests[1].authorization !== finalAuthorization) {
          throw new Error(`URL userinfo redirect ${fields[0]} = ${JSON.stringify(caseRequests[1])}, want ${fields[11]} Host=${finalHost} Authorization=${finalAuthorization ?? '@none'}`);
        }
      }
    }
    if (proxyConnectRows.length !== 7 || proxyConnectRequests.length !== proxyConnectRows.length ||
        proxyConnectResponseRows.length !== 2 || proxyConnectResponseRequests.length !== proxyConnectResponseRows.length ||
        proxyConnectHeaderLimitRows.length !== 1 || proxyConnectHeaderLimitRequests.length !== proxyConnectHeaderLimitRows.length ||
        proxyConnectTimeoutRows.length !== 3 || proxyConnectTimeoutRequests.length !== proxyConnectTimeoutRows.length ||
        tlsProxyConnectRequests.length !== 5 ||
        tlsProxyConnectRequests[0].method !== 'GET' || tlsProxyConnectRequests[1].method !== 'HEAD' ||
        tlsProxyConnectRequests[2].method !== 'GET' || tlsProxyConnectRequests[3].method !== 'GET' ||
        tlsProxyConnectRequests[4].method !== 'HEAD' ||
        tlsProxyConnectRequests.some((request) => request.host !== `127.0.0.1:${tlsPort}`)) {
      throw new Error(`CONNECT integration rows/proxy/callback/limit/timeout/target = ${proxyConnectRows.length}/${proxyConnectRequests.length}/${proxyConnectResponseRequests.length}/${proxyConnectHeaderLimitRequests.length}/${proxyConnectTimeoutRequests.length}/${JSON.stringify(tlsProxyConnectRequests)}, want 7/7/2/1/3/five verified target requests`);
    }
    if (nestedTLSProxyConnectRequests.length !== 7 ||
        nestedTLSProxyConnectRequests[0].authority !== `127.0.0.1:${tlsPort}` ||
        nestedTLSProxyConnectRequests[0].host !== `127.0.0.1:${tlsPort}` ||
        nestedTLSProxyConnectRequests[1].authority !== `wrong-name.invalid:${tlsPort}` ||
        nestedTLSProxyConnectRequests[2].authority !== `127.0.0.1:${tlsPort}` ||
        nestedTLSProxyConnectRequests[2].mode !== 'nested-connect' ||
        nestedTLSProxyConnectRequests[3].authority !== `127.0.0.1:${tlsPort}` ||
        nestedTLSProxyConnectRequests[3].mode !== 'nested-connect' ||
        nestedTLSProxyConnectRequests[4].authority !== `127.0.0.1:${tlsPort}` ||
        nestedTLSProxyConnectRequests[5].authority !== `example.com:${tlsPort}` ||
        nestedTLSProxyConnectRequests[6].authority !== `127.0.0.1:${tlsPort}` ||
        nestedTLSProxyTargetRequests.length !== 6 ||
        nestedTLSProxyTargetRequests.map((request) => request.pathname).join(',') !==
          '/proxy/nested,/proxy/nested-redirect,/proxy/nested-final,/proxy/nested-upload,/proxy/nested-environment,/proxy/nested-timeout' ||
        nestedTLSProxyTargetRequests.some((request) => request.host !==
          (request.pathname === '/proxy/nested-environment' ? `example.com:${tlsPort}` : `127.0.0.1:${tlsPort}`))) {
      throw new Error(`nested TLS proxy/origin requests = ${JSON.stringify({ proxy: nestedTLSProxyConnectRequests, target: nestedTLSProxyTargetRequests })}, want six target exchanges and one rejected target name`);
    }
    for (let index = 0; index < proxyConnectRows.length; index++) {
      const fields = proxyConnectRows[index];
      const authority = `${fields[2]}:${tlsPort}`;
      if (proxyConnectRequests[index].authority !== authority || proxyConnectRequests[index].host !== authority) {
        throw new Error(`CONNECT ${fields[0]} authority/Host = ${proxyConnectRequests[index].authority}/${proxyConnectRequests[index].host}, want ${authority}`);
      }
    }
    for (let index = 0; index < proxyConnectResponseRows.length; index++) {
      const fields = proxyConnectResponseRows[index];
      const authority = `${fields[6]}:${tlsPort}`;
      const request = proxyConnectResponseRequests[index];
      if (request.authority !== authority || request.host !== authority ||
          request.status !== Number(fields[1]) || request.header !== fields[2]) {
        throw new Error(`CONNECT response callback ${fields[0]} = ${JSON.stringify(request)}, want ${authority} status ${fields[1]} header ${fields[2]}`);
      }
    }
    for (let index = 0; index < proxyConnectHeaderLimitRows.length; index++) {
      const fields = proxyConnectHeaderLimitRows[index];
      const request = proxyConnectHeaderLimitRequests[index];
      if (request.authority !== fields[4] || request.host !== fields[4] || request.limit !== Number(fields[1])) {
        throw new Error(`CONNECT response header limit ${fields[0]} = ${JSON.stringify(request)}, want ${fields[4]} and ${fields[1]} bytes`);
      }
    }
    for (let index = 0; index < proxyConnectTimeoutRows.length; index++) {
      const fields = proxyConnectTimeoutRows[index];
      const request = proxyConnectTimeoutRequests[index];
      if (request.authority !== fields[4] || request.host !== fields[4] ||
          request.timeout !== Number(fields[1]) || request.source !== fields[5]) {
        throw new Error(`CONNECT timeout ${fields[0]} = ${JSON.stringify(request)}, want ${fields[4]} and ${fields[1]} ms`);
      }
    }
    if (gzipRows.length !== 16 || gzipRequests.length !== gzipRows.length ||
        gzipRows.some((fields) => gzipRequests.filter((request) => request.url === `/gzip/${fields[0]}`).length !== 1)) {
      throw new Error(`gzip integration rows/requests = ${gzipRows.length}/${gzipRequests.length}, want one request per fixture: ${JSON.stringify(gzipRequests.map((request) => request.url))}`);
    }
    if (gzipLimitRequests.length !== 1) throw new Error(`gzip output-limit requests = ${gzipLimitRequests.length}, want one`);
    if (requests.filter((request) => request.url === '/trailers').length !== 2 ||
        requests.filter((request) => request.url === '/trailers-redirect').length !== 1 ||
        requests.filter((request) => request.url === '/no-trailers').length !== 1) {
      throw new Error(`response trailer integration requests = ${JSON.stringify(requests.filter((request) => request.url === '/trailers' || request.url === '/trailers-redirect' || request.url === '/no-trailers'))}, want two final trailer responses and one redirect/no-trailer request`);
    }
    const requestTrailerRows = requests.filter((request) => request.url.startsWith('/request-trailers/'));
    if (requestTrailerRows.length !== 1 || requestTrailerRows[0].url !== '/request-trailers/valid-multiple' ||
        requestTrailerRows[0].method !== 'POST' || requestTrailerRows[0].body !== 'payload' ||
        requestTrailerRows[0].headers['transfer-encoding'] !== 'chunked' ||
        requestTrailerRows[0].headers['content-length'] !== undefined ||
        requestTrailerRows[0].headers.trailer !== 'X-Client-A,X-Client-B,X-Empty,X-Repeat,X-Zero') {
      throw new Error(`request trailer integration requests = ${JSON.stringify(requestTrailerRows)}, want one chunked request with sorted declarations and no Content-Length`);
    }
    const gzipReuse = ['auto-gzip-length', 'auto-gzip-chunked'].map((name) => gzipRequests.find((request) => request.url === `/gzip/${name}`));
    if (gzipReuse.some((request) => !request) || gzipReuse[0].remotePort !== gzipReuse[1].remotePort) {
      throw new Error(`Goose did not reuse its connection across fixed-length and chunked gzip responses: ${JSON.stringify(gzipReuse.map((request) => request?.remotePort))}`);
    }
    if (tlsHandshakeConnections !== 2) throw new Error(`Goose TLS handshake attempts = ${tlsHandshakeConnections}, want 2 (Session timeout and overall client timeout)`);
    if (responseSequenceErrors.length > 0) throw new Error(`response sequence request mismatch: ${responseSequenceErrors.join('; ')}`);
    if (expectContinueErrors.length > 0) throw new Error(`Expect: 100-continue peer assertion failed: ${expectContinueErrors.join('; ')}`);
    if (expectContinueRequests.length !== expectContinueRows.length ||
        expectContinueRows.some((fields) => expectContinueRequests.filter((request) => request.name === fields[0]).length !== 1)) {
      throw new Error(`Expect: 100-continue request count mismatch: ${JSON.stringify(expectContinueRequests)}`);
    }
    if (responseSequenceRequests.length !== responseSequenceRows.length ||
        responseSequenceRows.some((fields) => responseSequenceRequests.filter((name) => name === fields[0]).length !== 1)) {
      throw new Error(`response sequence peer requests = ${JSON.stringify(responseSequenceRequests)}, want one request for each fixture`);
    }
    const byPath = (pathname) => requests.filter((request) => request.url.split('?')[0] === pathname);
    const initial301 = byPath('/method-301');
    const final301 = byPath('/final-301');
    if (initial301.length !== 1 || initial301[0].method !== 'POST' || initial301[0].body !== 'payload') {
      throw new Error(`initial 301 request mismatch: ${JSON.stringify(initial301)}`);
    }
    if (final301.length !== 1 || final301[0].method !== 'GET' || final301[0].body !== '' ||
        final301[0].headers['content-type'] !== undefined || final301[0].headers['x-request-id'] !== 'redirect-fixture' ||
        final301[0].headers.referer !== `http://127.0.0.1:${port}/method-301`) {
      throw new Error(`301 redirect request mismatch: ${JSON.stringify(final301)}`);
    }
    const initial307 = byPath('/method-307');
    const final307 = byPath('/final-307');
    if (initial307.length !== 1 || initial307[0].method !== 'PUT' || initial307[0].body !== 'payload') {
      throw new Error(`initial 307 request mismatch: ${JSON.stringify(initial307)}`);
    }
    if (final307.length !== 1 || final307[0].method !== 'PUT' || final307[0].body !== 'payload' ||
        final307[0].headers['content-type'] !== 'text/plain' || final307[0].headers['x-request-id'] !== 'redirect-fixture') {
      throw new Error(`307 redirect request mismatch: ${JSON.stringify(final307)}`);
    }
    const bodyDropMiddle = byPath('/drop-body-middle');
    const bodyDropFinal = byPath('/drop-body-final');
    if (bodyDropMiddle.length !== 1 || bodyDropMiddle[0].method !== 'GET' || bodyDropMiddle[0].body !== '' ||
        ['content-type', 'content-encoding', 'content-language', 'content-location'].some((name) => bodyDropMiddle[0].headers[name] !== undefined) || bodyDropFinal.length !== 1 ||
        bodyDropFinal[0].method !== 'GET' || bodyDropFinal[0].body !== '' || bodyDropFinal[0].headers['content-type'] !== undefined) {
      throw new Error(`301→307 redirect restored a dropped request body: ${JSON.stringify({ bodyDropMiddle, bodyDropFinal })}`);
    }
    const policyRows = requests.filter((request) => request.url.startsWith('/matrix/'));
    const policyFinalRows = requests.filter((request) => request.url.startsWith('/matrix-final/'));
    if (policyRows.length !== 37 || policyFinalRows.length !== 23) {
      throw new Error(`redirect matrix counts = ${policyRows.length} starts and ${policyFinalRows.length} final requests, want 37 and 23`);
    }
    if (sequenceRows.length !== 16) throw new Error(`redirect sequence fixture rows = ${sequenceRows.length}, want 16`);
    for (const fields of sequenceRows) {
      const prefix = `/sequence/${fields[0]}?`;
      const sequenceRequests = requests.filter((request) => request.url.startsWith(prefix));
      const got = sequenceRequests.map((request) => `${request.method}:${request.body}:${request.headers['content-type'] ?? ''}`).join(';');
      if (got !== fields[4]) throw new Error(`redirect sequence ${fields[0]} trace = ${got}, want ${fields[4]}`);
    }
    const headRows = requests.filter((request) => request.url === '/head' || request.url.startsWith('/head?'));
    if (headRows.length !== 3 || headRows.some((request) => request.method !== 'HEAD' || request.body !== '')) {
      throw new Error(`HEAD integration requests mismatch: ${JSON.stringify(headRows)}`);
    }
    const headChunkedRows = requests.filter((request) => request.url === '/head-chunked');
    if (headChunkedRows.length !== 2 || headChunkedRows.some((request) => request.method !== 'HEAD' || request.body !== '')) {
      throw new Error(`chunked HEAD integration requests mismatch: ${JSON.stringify(headChunkedRows)}`);
    }
    const headerValidityRows = byPath('/header-validity');
    if (headerValidityRows.length !== 3 || headerValidityRows.some((request) => request.method !== 'GET')) {
      throw new Error(`header validity integration requests mismatch: ${JSON.stringify(headerValidityRows)}`);
    }
    const emptyBodyRows = byPath('/reuse-empty');
    if (emptyBodyRows.length !== 100 || emptyBodyRows.some((request) => request.method !== 'GET' || request.body !== '')) {
      throw new Error(`empty-body reuse requests mismatch: ${JSON.stringify(emptyBodyRows.length)}`);
    }
    const noContentRows = byPath('/reuse-no-content');
    if (noContentRows.length !== 4 || noContentRows.some((request) => request.method !== 'GET' || request.body !== '')) {
      throw new Error(`204 reuse requests mismatch: ${JSON.stringify(noContentRows.length)}`);
    }
    const emptyMethodRows = byPath('/empty-method');
    if (emptyMethodRows.length !== 1 || emptyMethodRows[0].method !== 'GET' || emptyMethodRows[0].body !== '') {
      throw new Error(`empty-method request mismatch: ${JSON.stringify(emptyMethodRows)}`);
    }
    const methodRows = byPath('/method-check');
    if (methodRows.length !== 2 || methodRows[0].method !== 'GET' || methodRows[1].method !== 'M-SEARCH' || methodRows.some((request) => request.body !== '')) {
      throw new Error(`method validation requests mismatch: ${JSON.stringify(methodRows)}`);
    }
    if (byPath('/bad-port').length !== 0) throw new Error('nonnumeric port reached the local HTTP peer');
    if (tlsRows.length !== 6 || tlsRequests.length !== 1 || tlsRequests[0].method !== 'GET' ||
        tlsRequests[0].pathname !== '/tls' || tlsRequests[0].body !== '') {
      throw new Error(`TLS integration cases/requests mismatch: ${JSON.stringify({ cases: tlsRows.length, requests: tlsRequests })}`);
    }
    if (plainHttpTlsErrors !== 1) throw new Error(`HTTPS-to-HTTP mismatch count = ${plainHttpTlsErrors}, want 1`);
    const timedHeaders = byPath('/timeout-headers');
    const timedBody = byPath('/timeout-body');
    if (timeoutRows.length !== 2 || timedHeaders.length !== 1 || timedBody.length !== 1) {
      throw new Error(`timeout integration cases/requests mismatch: ${JSON.stringify({ cases: timeoutRows.length, headers: timedHeaders, body: timedBody })}`);
    }
    const clientTimeoutBudgetRequests = requests.filter((request) => request.url.startsWith('/client-timeout/'));
    if (clientTimeoutBudgetRows.length !== 4 || clientTimeoutBudgetRequests.length !== 6 ||
        clientTimeoutBudgetRows.some((fields) => clientTimeoutBudgetRequests.filter((request) =>
          request.url === `/client-timeout/${fields[0]}`).length !== (fields[0] === 'before-headers' ? 2 : 1)) ||
        clientTimeoutBudgetRequests.filter((request) => request.url === '/client-timeout/redirect-final').length !== 1) {
      throw new Error(`client timeout budget integration cases/requests mismatch: ${JSON.stringify({
        cases: clientTimeoutBudgetRows.length,
        requests: clientTimeoutBudgetRequests.map((request) => request.url),
      })}`);
    }
    const clientTimeoutOptionRequests = requests.filter((request) => request.url.startsWith('/client-timeout-options/'));
    const requestTrailerOption = clientTimeoutOptionRequests.find((request) =>
      request.url === '/client-timeout-options/before-headers');
    const cookieJarFinal = clientTimeoutOptionRequests.find((request) =>
      request.url === '/client-timeout-options/redirect-final?case=cookie-jar');
    if (clientTimeoutOptionRows.length !== 5 || clientTimeoutOptionRequests.length !== 7 ||
        clientTimeoutOptionRows.some((fields) => clientTimeoutOptionRequests.filter((request) =>
          request.url === fields[1]).length !== 1) ||
        clientTimeoutOptionRequests.filter((request) =>
          request.url.startsWith('/client-timeout-options/redirect-final?case=')).length !== 2 ||
        !requestTrailerOption || requestTrailerOption.method !== 'POST' || requestTrailerOption.body !== 'payload' ||
        requestTrailerOption.trailers['x-request-trailer'] !== 'request-trailer' ||
        !cookieJarFinal || cookieJarFinal.headers.cookie !== 'timeout=option') {
      throw new Error(`client timeout option integration mismatch: ${JSON.stringify({
        cases: clientTimeoutOptionRows.length,
        requests: clientTimeoutOptionRequests.map((request) => ({
          url: request.url, method: request.method, body: request.body,
          cookie: request.headers.cookie, trailers: request.trailers,
        })),
      })}`);
    }
    const responseHeaderTimeoutRequests = requests.filter((request) =>
      request.url.startsWith('/response-header-timeout/'));
    if (responseHeaderTimeoutRows.length !== 8 || responseHeaderTimeoutRequests.length !== responseHeaderTimeoutRows.length + 1 ||
        responseHeaderTimeoutRows.some((fields) => responseHeaderTimeoutRequests.filter((request) =>
          request.url === `/response-header-timeout/${fields[0]}`).length !== 1) ||
        responseHeaderTimeoutRequests.filter((request) => request.url === '/response-header-timeout/redirect-final').length !== 1) {
      throw new Error(`response-header timeout integration cases/requests mismatch: ${JSON.stringify({
        cases: responseHeaderTimeoutRows.length,
        requests: responseHeaderTimeoutRequests.map((request) => request.url),
      })}`);
    }
    if (byPath('/no-location').length !== 1) throw new Error('3xx response without Location was followed');
    if (noLocationRows.length !== 2 || noLocationRequests.length !== 2 ||
        noLocationRequests.some((request) => request.method !== 'GET' || request.body !== '')) {
      throw new Error(`redirect-without-Location requests mismatch: ${JSON.stringify(noLocationRequests)}`);
    }
    for (const fields of noLocationRows) {
      const observed = noLocationRequests.filter((request) => request.case === fields[0]);
      if (observed.length !== 1 || observed[0].path !== fields[2]) {
        throw new Error(`redirect-without-Location ${fields[0]} was followed or omitted: ${JSON.stringify(observed)}`);
      }
    }
    const loop = byPath('/loop');
    if (loop.length !== 11 || loop[0].url !== '/loop?hop=0' || loop[10].url !== '/loop?hop=10') {
      throw new Error(`redirect limit request count/sequence mismatch: ${JSON.stringify(loop.map(({ url }) => url))}`);
    }
  } finally {
    if (child && child.exitCode === null && child.signalCode === null) {
      child.kill('SIGTERM');
      if (childClosed) await childClosed;
    }
    if (server.closeAllConnections) server.closeAllConnections();
    for (const socket of proxyConnectSockets) socket.destroy();
    for (const timer of nestedTLSProxyTimers) clearTimeout(timer);
    nestedTLSProxyTimers.clear();
    for (const socket of expectContinueSockets) socket.destroy();
    if (tlsServer.closeAllConnections) tlsServer.closeAllConnections();
    for (const socket of tlsHandshakeSockets) socket.destroy();
    for (const socket of responseSequenceSockets) socket.destroy();
    for (const timer of pendingResponseTimers) clearTimeout(timer);
    pendingResponseTimers.clear();
    if (httpListening) await new Promise((resolve) => server.close(resolve));
    if (expectContinuePort > 0) await new Promise((resolve) => expectContinueServer.close(resolve));
    if (tlsListening) await new Promise((resolve) => tlsServer.close(resolve));
    if (tlsHandshakeServer.listening) await new Promise((resolve) => tlsHandshakeServer.close(resolve));
    if (responseSequenceServer.listening) await new Promise((resolve) => responseSequenceServer.close(resolve));
    rmSync(tlsCertificate.directory, { recursive: true, force: true });
  }
  console.log('Gotro Goose HTTP client redirect/TLS/timeout integration test: ok');
}

async function runW2Socks5Integration() {
  const rows = readFileSync(path.join(root, 'W2/testdata/net_http_client_socks5.tsv'), 'utf8')
    .split('\n')
    .filter((line) => line.length > 0 && !line.startsWith('#'))
    .map((line) => line.split('|'));
  const certificate = testCertificate('w2-socks5');
  const serverErrors = [];
  const tunnelRequests = [];
  const targetRequests = [];
  let rejectedAuthCount = 0;
  const timeoutResponseClosures = [];
  const sockets = new Set();
  let child = null;
  let childOutput = '';
  const respond = (scheme) => (request, response) => {
    if (scheme === 'http' && request.method === 'GET' && request.url === '/socks5/proxy-env') {
      targetRequests.push({ name: 'proxy-environment', scheme, method: request.method, path: request.url });
      response.setHeader('X-Sentinel', 'socks5-environment-proxy-ok');
      response.writeHead(200);
      response.end('selected through environment proxy');
      return;
    }
    if (scheme === 'http' && request.method === 'GET' && request.url === '/socks5/client-timeout') {
      targetRequests.push({ name: 'client-timeout', scheme, method: request.method, path: request.url });
      let resolveClosed;
      timeoutResponseClosures.push(new Promise((resolve) => { resolveClosed = resolve; }));
      response.once('close', resolveClosed);
      return;
    }
    const fields = rows.find((candidate) => candidate[1] === scheme && candidate[4] === request.url);
    if (!fields || request.method !== fields[3]) {
      serverErrors.push(`target request = ${request.method} ${request.url}, want a ${scheme} fixture method/path`);
      response.writeHead(500, { Connection: 'close' });
      response.end('unexpected SOCKS5 target request');
      return;
    }
    targetRequests.push({ name: fields[0], scheme: fields[1], method: request.method, path: request.url });
    response.setHeader(fields[6], fields[7]);
    response.writeHead(Number(fields[5]));
    response.end('HEAD body is suppressed');
  };
  const targetHttp = httpServer.createServer(respond('http'));
  const targetHttps = httpsServer.createServer({
    key: readFileSync(certificate.keyPath),
    cert: readFileSync(certificate.certificatePath),
    minVersion: 'TLSv1.3',
    maxVersion: 'TLSv1.3',
  }, respond('https'));
  const socks5Server = net.createServer((client) => {
    sockets.add(client);
    client.once('close', () => sockets.delete(client));
    client.on('error', () => {});
    let pending = Buffer.alloc(0);
    let stage = 0;
    let authenticated = false;
    const onData = (chunk) => {
      pending = Buffer.concat([pending, chunk]);
      while (stage < 3) {
        if (stage === 0) {
          if (pending.length < 2) return;
          const methodCount = pending[1];
          if (pending.length < 2 + methodCount) return;
          const methods = pending.subarray(2, 2 + methodCount);
          const method = pending[0] === 5 && methods.includes(2) ? 2
            : pending[0] === 5 && methods.includes(0) ? 0 : 0xff;
          if (method === 0xff) {
            client.write(Buffer.from([5, 0xff]));
            client.destroy();
            return;
          }
          pending = pending.subarray(2 + methodCount);
          client.write(Buffer.from([5, method]));
          authenticated = method === 2;
          stage = method === 2 ? 1 : 2;
          continue;
        }
        if (stage === 1) {
          if (pending.length < 2) return;
          const usernameLength = pending[1];
          if (pending.length < 2 + usernameLength + 1) return;
          const passwordLengthAt = 2 + usernameLength;
          const passwordLength = pending[passwordLengthAt];
          const authLength = passwordLengthAt + 1 + passwordLength;
          if (pending.length < authLength) return;
          const username = pending.subarray(2, passwordLengthAt).toString('utf8');
          const password = pending.subarray(passwordLengthAt + 1, authLength).toString('utf8');
          if (pending[0] !== 1 || username !== 'test@user' || password !== 'p:ss') {
            rejectedAuthCount++;
            client.write(Buffer.from([1, 1]));
            client.destroy();
            return;
          }
          pending = pending.subarray(authLength);
          client.write(Buffer.from([1, 0]));
          stage = 2;
          continue;
        }
        if (pending.length < 4) return;
        const addressType = pending[3];
        let addressLength;
        if (addressType === 1) addressLength = 4;
        else if (addressType === 4) addressLength = 16;
        else if (addressType === 3) {
          if (pending.length < 5) return;
          addressLength = 1 + pending[4];
        } else {
          serverErrors.push(`SOCKS5 address type = ${addressType}, want IPv4, IPv6, or domain`);
          client.destroy();
          return;
        }
        const requestLength = 4 + addressLength + 2;
        if (pending.length < requestLength) return;
        if (pending[0] !== 5 || pending[1] !== 1 || pending[2] !== 0) {
          serverErrors.push(`invalid SOCKS5 CONNECT header ${pending.subarray(0, 4).toString('hex')}`);
          client.destroy();
          return;
        }
        let host;
        let portAt;
        if (addressType === 1) {
          host = [...pending.subarray(4, 8)].join('.');
          portAt = 8;
        } else if (addressType === 4) {
          const address = pending.subarray(4, 20);
          host = Array.from({ length: 8 }, (_, index) => address.readUInt16BE(index * 2).toString(16)).join(':');
          portAt = 20;
        } else {
          const length = pending[4];
          host = pending.subarray(5, 5 + length).toString('utf8');
          portAt = 5 + length;
        }
        const port = pending.readUInt16BE(portAt);
        const extra = pending.subarray(requestLength);
        const targetScheme = port === targetHttp.address()?.port ? 'http'
          : port === targetHttps.address()?.port ? 'https' : '';
        const targetFields = rows.find((fields) => fields[1] === targetScheme);
        if (!targetFields || (host !== '127.0.0.1' && host !== 'localhost' && host !== 'proxyenv.test')) {
          serverErrors.push(`SOCKS5 target = ${host}:${port}, want one of the local test targets`);
          client.write(Buffer.from([5, 5, 0, 1, 0, 0, 0, 0, 0, 0]));
          client.destroy();
          return;
        }
        tunnelRequests.push({ scheme: targetFields[1], host, port, addressType, authenticated });
        stage = 3;
        client.pause();
        client.removeListener('data', onData);
        const target = net.connect({ host: '127.0.0.1', port });
        sockets.add(target);
        target.once('close', () => sockets.delete(target));
        target.on('error', (error) => {
          serverErrors.push(`SOCKS5 target connect: ${error.message}`);
          client.destroy();
        });
        target.once('connect', () => {
          client.write(Buffer.from([5, 0, 0, 1, 0, 0, 0, 0, 0, 0]));
          if (extra.length > 0) target.write(extra);
          client.pipe(target);
          target.pipe(client);
          client.resume();
        });
      }
    };
    client.on('data', onData);
  });

  try {
    await Promise.all([
      new Promise((resolve, reject) => {
        targetHttp.once('error', reject);
        targetHttp.listen(0, '127.0.0.1', resolve);
      }),
      new Promise((resolve, reject) => {
        targetHttps.once('error', reject);
        targetHttps.listen(0, '127.0.0.1', resolve);
      }),
    ]);
    await new Promise((resolve, reject) => {
      socks5Server.once('error', reject);
      socks5Server.listen(0, '127.0.0.1', resolve);
    });

    child = spawn(goose, ['run', 'W2/http/client/Socks5_integration.goose'], {
      cwd: root,
      env: {
        ...process.env,
        GOTRO_W2_SOCKS5_PORT: String(socks5Server.address().port),
        GOTRO_W2_SOCKS5_HTTP_PORT: String(targetHttp.address().port),
        GOTRO_W2_SOCKS5_TLS_PORT: String(targetHttps.address().port),
        GOTRO_W2_SOCKS5_CA_PATH: certificate.certificatePath,
        HTTP_PROXY: `socks5h://test%40user:p%3Ass@127.0.0.1:${socks5Server.address().port}`,
        http_proxy: '',
        HTTPS_PROXY: '',
        https_proxy: '',
        NO_PROXY: '',
        no_proxy: '',
        REQUEST_METHOD: '',
      },
      stdio: ['ignore', 'pipe', 'pipe'],
    });
    child.stdout.setEncoding('utf8');
    child.stderr.setEncoding('utf8');
    child.stdout.on('data', (chunk) => { childOutput = (childOutput + chunk).slice(-4096); });
    child.stderr.on('data', (chunk) => { childOutput = (childOutput + chunk).slice(-4096); });
    const result = await new Promise((resolve, reject) => {
      const timeout = setTimeout(() => child.kill('SIGKILL'), 60000);
      child.once('error', reject);
      child.once('close', (code, signal) => {
        clearTimeout(timeout);
        resolve({ code, signal });
      });
    });
    if (result.code !== 0 || result.signal !== null) {
      throw new Error(`Goose SOCKS5 client integration exited ${JSON.stringify(result)}: ${childOutput}`);
    }
    if (timeoutResponseClosures.length !== 2) {
      throw new Error(`SOCKS5 client timeout requests = ${timeoutResponseClosures.length}, want 2`);
    }
    const clientTimeoutClosed = await Promise.race([
      Promise.all(timeoutResponseClosures).then(() => true),
      new Promise((resolve) => setTimeout(() => resolve(false), 3000)),
    ]);
    if (!clientTimeoutClosed) throw new Error('SOCKS5 target sockets did not close after Client.Timeout');
    if (rows.length !== 4 || targetRequests.length !== rows.length + 3 || tunnelRequests.length !== rows.length + 3 || serverErrors.length > 0) {
      throw new Error(`SOCKS5 integration rows/tunnels/target requests = ${rows.length}/${JSON.stringify(tunnelRequests)}/${JSON.stringify(targetRequests)}; errors=${serverErrors.join('; ')}`);
    }
    for (const fields of rows) {
      const wantAddressType = fields[2] === 'localhost' ? 3 : 1;
      const authenticatedTunnelCount = rows.filter((candidate) => candidate[1] === fields[1] &&
        candidate[2] === fields[2] && candidate[9] !== '-').length;
      const wantTunnelCount = (fields[1] === 'http' && fields[2] === '127.0.0.1' ? 2 : 1) + authenticatedTunnelCount;
      if (tunnelRequests.filter((request) => request.scheme === fields[1] && request.host === fields[2] && request.addressType === wantAddressType).length !== wantTunnelCount ||
          targetRequests.filter((request) => request.name === fields[0] && request.method === fields[3] && request.path === fields[4]).length !== 1) {
        throw new Error(`SOCKS5 ${fields[0]} did not traverse the expected verified tunnel count ${wantTunnelCount}: ${JSON.stringify({ tunnelRequests, targetRequests })}`);
      }
    }
    if (tunnelRequests.filter((request) => request.authenticated).length !== 3) {
      throw new Error('SOCKS5 URL-userinfo authentication was not exercised for explicit and environment requests');
    }
    if (rejectedAuthCount !== 1) {
      throw new Error(`SOCKS5 invalid credentials were rejected ${rejectedAuthCount} times, want once`);
    }
    if (tunnelRequests.filter((request) => request.host === 'proxyenv.test' && request.addressType === 3).length !== 2 ||
        targetRequests.filter((request) => request.name === 'proxy-environment').length !== 1) {
      throw new Error('DoWithProxyFromEnvironment did not select its SOCKS5h proxy exactly once');
    }
    if (targetRequests.filter((request) => request.name === 'client-timeout').length !== 2) {
      throw new Error('SOCKS5 explicit and environment client-timeout requests were not both observed');
    }
    console.log('Goose SOCKS5 and environment proxy integration checks: ok');
  } finally {
    if (child !== null && child.exitCode === null && child.signalCode === null) child.kill('SIGTERM');
    for (const socket of sockets) socket.destroy();
    if (socks5Server.listening) await new Promise((resolve) => socks5Server.close(resolve));
    if (targetHttp.listening) await new Promise((resolve) => targetHttp.close(resolve));
    if (targetHttps.listening) await new Promise((resolve) => targetHttps.close(resolve));
    rmSync(certificate.directory, { recursive: true, force: true });
  }
}

async function runPostgresIntegration() {
  const sockets = new Set();
  const counts = { startup: 0, sslRequest: 0, sslRefusal: 0, parse: 0, bind: 0, describe: 0, execute: 0, sync: 0 };
  let serverError = null;
  let baseTableCreateCalls = 0;
  let rollbackBaseTableCreateCalls = 0;
  const allowCounts = { connections: 0, plaintextStartup: 0, sslRequest: 0, handshake: 0, startup: 0 };
  let allowServerError = null;
  const message = (kind, body = Buffer.alloc(0)) => {
    const header = Buffer.alloc(5);
    header[0] = kind.charCodeAt(0);
    header.writeInt32BE(body.length + 4, 1);
    return Buffer.concat([header, body]);
  };
  const authAndReady = Buffer.concat([
    message('R', Buffer.alloc(4)),
    message('Z', Buffer.from('I')),
  ]);
  const tlsCounts = { sslRequest: 0, handshake: 0, startup: 0, tls12: 0, tls13: 0 };
  const certificate = testCertificate('postgres');
  const tls13Context = nodeTls.createSecureContext({
    key: readFileSync(certificate.keyPath),
    cert: readFileSync(certificate.certificatePath),
    minVersion: 'TLSv1.3',
    maxVersion: 'TLSv1.3',
  });
  const tls12Context = nodeTls.createSecureContext({
    key: readFileSync(certificate.keyPath),
    cert: readFileSync(certificate.certificatePath),
    minVersion: 'TLSv1.2',
    maxVersion: 'TLSv1.2',
  });
  const rowDescription = (() => {
    const columns = [
      { name: 'answer', oid: 20, size: 8 },
      { name: 'ratio', oid: 701, size: 8 },
      { name: 'positive_infinity', oid: 701, size: 8 },
      { name: 'negative_infinity', oid: 701, size: 8 },
      { name: 'nan', oid: 701, size: 8 },
      { name: 'uint_max', oid: 1700, size: -1 },
      { name: 'negative_uint', oid: 1700, size: -1 },
      { name: 'uint_overflow', oid: 1700, size: -1 },
      { name: 'null_uint', oid: 1700, size: -1 },
      { name: 'bound_uint64', oid: 1700, size: -1 },
      { name: 'int64_max', oid: 1700, size: -1 },
      { name: 'int64_min', oid: 1700, size: -1 },
      { name: 'int64_overflow', oid: 1700, size: -1 },
      { name: 'null_int64', oid: 1700, size: -1 },
      { name: 'epoch_date', oid: 1082, size: 4 },
      { name: 'leap_day', oid: 1082, size: 4 },
      { name: 'null_date', oid: 1082, size: 4 },
      { name: 'invalid_date', oid: 25, size: -1 },
      { name: 'year_zero_date', oid: 25, size: -1 },
      { name: 'timestamp_offset', oid: 1184, size: 8 },
      { name: 'uuid_value', oid: 2950, size: 16 },
      { name: 'null_uuid', oid: 2950, size: 16 },
      { name: 'text_array', oid: 1009, size: -1 },
      { name: 'integer_array', oid: 1016, size: -1 },
      { name: 'boolean_array', oid: 1000, size: -1 },
      { name: 'float_array', oid: 1022, size: -1 },
      { name: 'numeric_wide', oid: 1700, size: -1 },
      { name: 'numeric_negative', oid: 1700, size: -1 },
      { name: 'numeric_null', oid: 1700, size: -1 },
      { name: 'numeric_nan', oid: 1700, size: -1 },
      { name: 'numeric_positive_infinity', oid: 1700, size: -1 },
      { name: 'numeric_negative_infinity', oid: 1700, size: -1 },
    ];
    const body = Buffer.alloc(2 + columns.reduce((size, column) => size + Buffer.byteLength(column.name) + 1 + 18, 0));
    let offset = 0;
    body.writeInt16BE(columns.length, offset); offset += 2;
    for (const column of columns) {
      const name = Buffer.from(`${column.name}\0`);
      name.copy(body, offset); offset += name.length;
      body.writeUInt32BE(0, offset); offset += 4; // table OID
      body.writeInt16BE(0, offset); offset += 2; // attribute number
      body.writeUInt32BE(column.oid, offset); offset += 4;
      body.writeInt16BE(column.size, offset); offset += 2;
      body.writeInt32BE(-1, offset); offset += 4; // type modifier
      body.writeInt16BE(0, offset); offset += 2; // text format
    }
    return message('T', body);
  })();
  const dataRow = (() => {
    const values = ['42', '1.25', 'Infinity', '-Infinity', 'NaN', '18446744073709551615', '-1', '18446744073709551616', null, '18446744073709551615', '9223372036854775807', '-9223372036854775808', '9223372036854775808', null, '1970-01-01', '2024-02-29', null, 'not-a-date', '0000-01-01', '2024-02-29 12:34:56.123456+02:30', '00112233-4455-6677-8899-aabbccddeeff', null, '{alpha,"NULL",NULL,""}', '{1,-2,3}', '{t,f}', '{1.25,-2.5,Infinity,NaN}', '12345678901234567890123456789012345678901234567890.0012300', '-9876543210987654321098765432109876543210.012300', null, 'NaN', 'Infinity', '-Infinity'];
    const body = Buffer.alloc(2 + values.reduce((size, value) => size + 4 + (value === null ? 0 : Buffer.byteLength(value)), 0));
    body.writeInt16BE(values.length, 0);
    let offset = 2;
    for (const value of values) {
      if (value === null) {
        body.writeInt32BE(-1, offset); offset += 4;
        continue;
      }
      const bytes = Buffer.from(value);
      body.writeInt32BE(bytes.length, offset); offset += 4;
      bytes.copy(body, offset); offset += bytes.length;
    }
    return message('D', body);
  })();
  const commandComplete = message('C', Buffer.from('SELECT 1\0'));
  const noRowsCommandComplete = message('C', Buffer.from('SELECT 0\0'));
  const sequenceSelect = 'SELECT COALESCE(MAX(id)+1,1) FROM sequence_samples';
  const sequenceAlter = 'ALTER SEQUENCE sequence_samples_id_seq RESTART WITH 43';
  const initTriggerPrefix = 'CREATE OR REPLACE FUNCTION timestamp_changer() RETURNS trigger AS $$';
  const isInitTrigger = (query) => query.startsWith(initTriggerPrefix)
    && query.includes("IF (OLD.data <> NEW.data) THEN")
    && query.endsWith('END; $$ LANGUAGE plpgsql;');
  const initFunctionPrefixes = [
    'CREATE OR REPLACE FUNCTION jsonb_merge(JSONB, JSONB)',
    'CREATE OR REPLACE FUNCTION eng_num(num INT)',
    'CREATE OR REPLACE FUNCTION alnum_str(str TEXT)',
    'CREATE OR REPLACE FUNCTION trim_dates(str TEXT)',
    'CREATE OR REPLACE FUNCTION trim_date(str TEXT)',
    'CREATE OR REPLACE FUNCTION yymm_date(str TEXT)',
    'CREATE OR REPLACE FUNCTION distance(lat1 float, long1 float, lat2 float, long2 float)',
    'CREATE OR REPLACE FUNCTION emails_join(data JSONB)',
    'CREATE OR REPLACE FUNCTION is_num(text)',
  ];
  const isInitFunction = (query) => initFunctionPrefixes.some((prefix) => query.startsWith(prefix));
  const baseIndexCountQuery = 'SELECT COUNT(*) FROM pg_indexes WHERE indexname = $1';
  const baseTriggerCountQuery = 'SELECT COUNT(*) FROM pg_trigger WHERE tgname = $1';
  const baseIndexNames = [
    'sample_records__is_deleted__index',
    'sample_records__modified_at__index',
    'sample_records__unique__pattern',
    'sample_records_data_idx',
    '_log_sample_records__record_id__idx',
    '_log_sample_records__date__idx',
    '_log_sample_records__user_id__idx',
    'rollback_records__is_deleted__index',
    'rollback_records__modified_at__index',
    'rollback_records__unique__pattern',
    'rollback_records_data_idx',
    '_log_rollback_records__record_id__idx',
    '_log_rollback_records__date__idx',
    '_log_rollback_records__user_id__idx',
  ];
  const baseTableDdlTag = (query) => {
    if (query.startsWith('CREATE TABLE IF NOT EXISTS sample_records (')
        || query.startsWith('CREATE TABLE IF NOT EXISTS _log_sample_records (')
        || query.startsWith('CREATE TABLE IF NOT EXISTS rollback_records (')
        || query.startsWith('CREATE TABLE IF NOT EXISTS _log_rollback_records (')) return 'CREATE TABLE';
    if (query.startsWith('CREATE INDEX IF NOT EXISTS sample_records__')
        || query.startsWith('CREATE INDEX IF NOT EXISTS sample_records_data_idx ON sample_records USING GIN(data)')
        || query.startsWith('CREATE INDEX IF NOT EXISTS _log_sample_records__')
        || query.startsWith('CREATE INDEX IF NOT EXISTS rollback_records__')
        || query.startsWith('CREATE INDEX IF NOT EXISTS rollback_records_data_idx ON rollback_records USING GIN(data)')
        || query.startsWith('CREATE INDEX IF NOT EXISTS _log_rollback_records__')) return 'CREATE INDEX';
    if (query === 'DROP TRIGGER IF EXISTS sample_records__timestamp_changer ON sample_records') return 'DROP TRIGGER';
    if (query === 'CREATE TRIGGER sample_records__timestamp_changer BEFORE UPDATE ON sample_records FOR EACH ROW EXECUTE PROCEDURE timestamp_changer();') return 'CREATE TRIGGER';
    if (query === 'DROP TRIGGER IF EXISTS rollback_records__timestamp_changer ON rollback_records') return 'DROP TRIGGER';
    if (query === 'CREATE TRIGGER rollback_records__timestamp_changer BEFORE UPDATE ON rollback_records FOR EACH ROW EXECUTE PROCEDURE timestamp_changer();') return 'CREATE TRIGGER';
    return null;
  };
  const baseTableIndexFailureQuery = 'CREATE INDEX IF NOT EXISTS rollback_records__is_deleted__index ON rollback_records(is_deleted);';
  const dynamicCrudWriteFailureQuery = 'UPDATE rejected_records SET name = $1, updated_by = $2 WHERE id = $3';
  const mutationQueries = new Map([
    ['UPDATE sample_records SET deleted_by = $1, is_deleted = $2 WHERE id = $3', {
      bindValues: [['7'], ['t', 'true'], ['42']], commandComplete: 'UPDATE 1',
    }],
    ['UPDATE sample_records SET is_deleted = $1, restored_by = $2 WHERE id = $3', {
      bindValues: [['f', 'false'], ['7'], ['42']], commandComplete: 'UPDATE 1',
    }],
    ['UPDATE sample_records SET name = $1, unique_id = $2, updated_by = $3 WHERE id = $4', {
      bindValues: [['updated name', 'Mixed unique update', 'Mixed unique upsert'], ['record-key'], ['7'], ['42']],
      commandComplete: 'UPDATE 1',
    }],
    ['UPDATE sample_records SET data = $1, unique_id = $2, updated_by = $3 WHERE id = $4', {
      bindValues: [['{"name":"Grace"}'], ['record-key'], ['7'], ['42']], commandComplete: 'UPDATE 1',
    }],
    ['UPDATE sample_records SET data = $1, updated_by = $2 WHERE id = $3', {
      bindValues: [['{"name":"No unique ID"}'], ['7'], ['43']], commandComplete: 'UPDATE 1',
    }],
    ['UPDATE sample_records SET score = $1, updated_by = $2 WHERE id = $3', {
      bindValues: [['99'], ['7'], ['43']], commandComplete: 'UPDATE 1',
    }],
    ['UPDATE sample_records SET active = $1, data = $2, name = $3, nullable_value = $4, score = $5, updated_by = $6 WHERE id = $7', {
      bindValues: [['f', 'false'], ['{"role":"admin","weight":2.5}'], ['Mixed update'], [null], ['42'], ['7'], ['43']],
      commandComplete: 'UPDATE 1',
    }],
    ['UPDATE sample_records SET active = $1, id = $2, name = $3, updated_by = $4 WHERE id = $5', {
      bindValues: [['t', 'true'], ['42'], ['Mixed id upsert'], ['7'], ['42']],
      commandComplete: 'UPDATE 1',
    }],
    [dynamicCrudWriteFailureQuery, {
      bindValues: [['Rejected update'], ['7'], ['404']], commandComplete: 'UPDATE 0',
    }],
    ['UPDATE row_records SET deleted_by = $1, is_deleted = $2 WHERE id = $3', {
      bindValues: [['7'], ['t', 'true'], ['42']], commandComplete: 'UPDATE 1',
    }],
    ['UPDATE row_records SET is_deleted = $1, restored_by = $2 WHERE id = $3', {
      bindValues: [['f', 'false'], ['7'], ['42']], commandComplete: 'UPDATE 1',
    }],
    ['UPDATE row_records SET data = $1, unique_id = $2, updated_by = $3 WHERE id = $4', {
      bindValues: [['{"name":"Grace"}'], ['row-key'], ['7', '99'], ['42', '404']],
      commandComplete: 'UPDATE 1', commandCompleteByBind: new Map([['404', 'UPDATE 0']]),
    }],
    ['UPDATE row_records SET data = $1, nullable_value = $2, unique_id = $3, updated_by = $4 WHERE id = $5', {
      bindValues: [['{"name":"Updated with null"}', '{"name":"Upsert with null"}', '{"name":"Indate with null"}'], [null], ['row-null'], ['7'], ['72']],
      validateBinds: (values) => values.length === 5 && [
        '{"name":"Updated with null"}', '{"name":"Upsert with null"}', '{"name":"Indate with null"}',
      ].includes(values[0])
        && values[1] === null && values[2] === 'row-null' && values[3] === '7' && values[4] === '72',
      commandComplete: 'UPDATE 1',
    }],
    ['DELETE FROM row_records WHERE id = $1', {
      bindValues: [['42', '404']], commandComplete: 'DELETE 1',
      commandCompleteByBind: new Map([['404', 'DELETE 0']]),
    }],
    ['UPDATE session_records SET deleted_by = $1, is_deleted = TRUE WHERE unique_id = $2 AND NOT is_deleted', {
      bindValues: [['1'], ['session-delete-key']], commandComplete: 'UPDATE 1',
    }],
    ['INSERT INTO session_records (unique_id, data, created_by) VALUES ($1, $2::jsonb, 1)', {
      validateBinds: (values) => values.length === 2 && (
        (values[0] === 'session-float-rounding' && values[1] === '{"value":0.100000000000000005}')
        || (values[0] === 'session-number-rounding' && values[1] === '{"value":9007199254740993,"expired_at":1900000000}')
      ),
      commandComplete: 'INSERT 0 1',
    }],
  ]);
  const renameFailureQuery = 'ALTER TABLE "broken_items" RENAME TO "items"';
  const renameQueries = new Map([
    ['ALTER TABLE "legacy_items" RENAME TO "items"', 'ALTER TABLE'],
    ['ALTER TRIGGER "legacy_items__trigger" ON "items" RENAME TO "items__trigger"', 'ALTER TRIGGER'],
    ['ALTER SEQUENCE "legacy_items_id_seq" RENAME TO "items_id_seq"', 'ALTER SEQUENCE'],
    ['ALTER TABLE "_log_legacy_items" RENAME TO "_log_items"', 'ALTER TABLE'],
    ['ALTER SEQUENCE "_log_legacy_items_id_seq" RENAME TO "_log_items_id_seq"', 'ALTER SEQUENCE'],
    [renameFailureQuery, 'ALTER TABLE'],
  ]);
  const scalarQueries = new Map([
    ['SELECT 42::bigint', { name: 'value', oid: 20, size: 8, values: ['42'] }],
    ['SELECT NULL::bigint', { name: 'value', oid: 20, size: 8, values: [null] }],
    ['SELECT 42::bigint WHERE FALSE', { name: 'value', oid: 20, size: 8, values: null }],
    ['SELECT 12345678901234567890123456789012345678901234567890.0012300::numeric', {
      name: 'value', oid: 1700, size: -1, values: ['12345678901234567890123456789012345678901234567890.0012300'],
    }],
    ["SELECT 'NaN'::numeric", { name: 'value', oid: 1700, size: -1, values: ['NaN'] }],
    ["SELECT '-Infinity'::numeric", { name: 'value', oid: 1700, size: -1, values: ['-Infinity'] }],
    ['SELECT NULL::numeric', { name: 'value', oid: 1700, size: -1, values: [null] }],
    ['SELECT 1::numeric WHERE FALSE', { name: 'value', oid: 1700, size: -1, values: null }],
    ["SELECT '1.2.3'::text", { name: 'value', oid: 25, size: -1, values: ['1.2.3'] }],
    ['SELECT $1::numeric', {
      name: 'value', oid: 1700, size: -1,
      values: ['-9876543210987654321098765432109876543210.012300'],
      bind: ['-9876543210987654321098765432109876543210.012300'],
    }],
    ['SELECT $1::bigint', { name: 'value', oid: 20, size: 8, values: ['73'], bind: ['73'] }],
    ['SELECT $1::text IS NULL AND $2::bigint = 73', {
      name: 'value', oid: 16, size: 1, values: ['t'],
      validateBinds: (values) => values.length === 2 && values[0] === null && values[1] === '73',
    }],
    ['SELECT $1::jsonb::text AS value', {
      name: 'value', oid: 25, size: -1, values: ['{"a": 1, "z": 18446744073709551615}'],
      validateBinds: (values) => values.length === 1 && values[0] === '{"a":1,"z":18446744073709551615}',
    }],
    ['INSERT INTO scores( score ) VALUES ( $1 ) RETURNING id', { name: 'id', oid: 20, size: 8, values: ['88'], bind: ['42'] }],
    ['INSERT INTO users( name ) VALUES ( $1 ) RETURNING id', { name: 'id', oid: 20, size: 8, values: ['89'], bind: ['Ada'] }],
    ['INSERT INTO users( name, unique_id, created_by ) VALUES ( $1, $2, $3 ) RETURNING id', {
      name: 'id', oid: 20, size: 8, values: ['90'], bind: ['Grace', 'new-key', '7'],
    }],
    ['INSERT INTO sample_records( id, name, unique_id, created_by ) VALUES ( $1, $2, $3, $4 ) RETURNING id', {
      name: 'id', oid: 20, size: 8, valuesByBind: new Map([['44', ['44']], ['47', ['47']]]),
      bindValues: [['44', '47'], ['Inserted by ID', 'Mixed positive upsert'], ['id-upsert-key', 'positive-upsert-key'], ['7']],
    }],
    ['INSERT INTO sample_records( name, unique_id, created_by ) VALUES ( $1, $2, $3 ) RETURNING id', {
      name: 'id', oid: 20, size: 8, values: null,
      bindValues: [['Inserted by unique ID', 'Inserted with zero id'], ['new-upsert-key', 'zero-id-upsert-key'], ['7']],
      valuesByBind: new Map([['Inserted by unique ID', ['45']], ['Inserted with zero id', ['95']]]),
    }],
    ['INSERT INTO sample_records( data, unique_id, created_by ) VALUES ( $1, $2, $3 ) RETURNING id', {
      name: 'id', oid: 20, size: 8, values: ['46'], bind: ['{"name":"Ada"}', 'base-new-key', '7'],
    }],
    ['INSERT INTO sample_records( active, data, name, nullable_value, score, unique_id, created_by ) VALUES ( $1, $2, $3, $4, $5, $6, $7 ) RETURNING id', {
      name: 'id', oid: 20, size: 8, values: ['91'],
      bindValues: [['t', 'true'], ['{"role":"editor","weight":1.25}'], ['Mixed insert'], [null], ['31'], ['mixed-insert-key'], ['7']],
    }],
    ['INSERT INTO sample_records( name, created_by ) VALUES ( $1, $2 ) RETURNING id', {
      name: 'id', oid: 20, size: 8, values: ['94'], bind: ['Forced any', '7'],
    }],
    ['INSERT INTO sample_records( name, score, unique_id, created_by ) VALUES ( $1, $2, $3, $4 ) RETURNING id', {
      name: 'id', oid: 20, size: 8, values: ['93'], bind: ['Inserted by Any', '55', 'any-new-key', '7'],
    }],
    ['SELECT id FROM row_records WHERE unique_id = $1', {
      name: 'id', oid: 20, size: 8, values: null,
      validateBinds: (values) => values.length === 1 && ['row-insert', 'row-key', 'row-null'].includes(values[0]),
      valuesByBind: new Map([['row-insert', null], ['row-key', ['42']], ['row-null', null]]),
    }],
    ['SELECT COUNT(*) FROM row_records WHERE id = $1', {
      name: 'count', oid: 20, size: 8, values: null, bind: ['42', '72'],
      valuesByBind: new Map([['42', ['1']], ['72', ['1']]]),
    }],
    ['INSERT INTO row_records( data, rank, unique_id, created_by ) VALUES ( $1, $2, $3, $4 ) RETURNING id', {
      name: 'id', oid: 20, size: 8, values: null,
      validateBinds: (values) => values.length === 4 && values[0] === '{"name":"Inserted"}'
        && values[1] === '12' && values[2] === 'row-insert' && values[3] === '7',
      valuesByBind: new Map([["{\"name\":\"Inserted\"}", ['70']]]),
    }],
    ['INSERT INTO row_records( nullable_value, unique_id, created_by ) VALUES ( $1, $2, $3 ) RETURNING id', {
      name: 'id', oid: 20, size: 8, values: ['72'],
      validateBinds: (values) => values.length === 3 && values[0] === null
        && values[1] === 'row-null' && values[2] === '7',
    }],
    ['INSERT INTO row_records( data, unique_id, created_by ) VALUES ( $1, $2, $3 ) RETURNING id', {
      name: 'id', oid: 20, size: 8, values: null,
      validateBinds: (values) => values.length === 3 && values[0] === '{"name":"Indate"}'
        && values[1] === 'row-indate' && values[2] === '7',
      valuesByBind: new Map([["{\"name\":\"Indate\"}", ['71']]]),
    }],
    ['SELECT $1::float8', { name: 'value', oid: 701, size: 8, values: ['1.25'], bind: ['1.25'] }],
    ['SELECT $1::boolean', { name: 'value', oid: 16, size: 1, values: ['t'], bind: ['true', 't'] }],
    ['SELECT $1::text', { name: 'value', oid: 25, size: -1, values: ['owned result'], bind: ['owned result'] }],
    ['SELECT $1::timestamptz IS NOT NULL AND $2::timestamptz IS NOT NULL', {
      name: 'value', oid: 16, size: 1, values: ['t'],
      bindValues: [
        ['2024-02-29 12:34:56.123456789Z'],
        ['0001-01-02 03:04:05.001Z BC'],
      ],
    }],
    ["SELECT encode($1::bytea, 'hex')", {
      name: 'value', oid: 25, size: -1, values: null, bind: ['\\x00017f80ff', '\\x'],
      valuesByBind: new Map([['\\x00017f80ff', ['00017f80ff']], ['\\x', ['']]]),
    }],
    ["SELECT CASE WHEN jsonb_typeof(data->'value') = 'number' THEN 'n:' || (data->>'value') ELSE 's:' || CASE WHEN jsonb_typeof(data->'value') IN ('array','object','null') THEN '' ELSE COALESCE(data->>'value','') END END FROM session_records WHERE unique_id = $1 AND NOT is_deleted", {
      name: 'value', oid: 25, size: -1, values: null,
      bind: ['session-key', 'session-int-key', 'session-array-key', 'session-object-key', 'session-null-key', 'session-float-rounding', 'session-number-rounding'],
      valuesByBind: new Map([
        ['session-key', ['s:session-value']], ['session-int-key', ['n:123']],
        ['session-array-key', ['s:']], ['session-object-key', ['s:']], ['session-null-key', ['s:']],
        ['session-float-rounding', ['n:0.100000000000000005']], ['session-number-rounding', ['n:9007199254740993']],
      ]),
    }],
    ["SELECT CASE WHEN jsonb_typeof(data->'value') = 'number' THEN 'n:' || COALESCE(data->>'value','') WHEN jsonb_typeof(data->'value') = 'boolean' THEN 'b:' || CASE WHEN data->'value' = 'true'::jsonb THEN '1' ELSE '0' END ELSE 's:' || COALESCE(data->>'value','') END FROM session_records WHERE unique_id = $1 AND NOT is_deleted", {
      name: 'value', oid: 25, size: -1, values: null, bind: ['session-int-key', 'session-bool-key', 'session-number-rounding'],
      valuesByBind: new Map([['session-int-key', ['n:123']], ['session-bool-key', ['b:1']], ['session-number-rounding', ['n:9007199254740993']]]),
    }],
    ["SELECT COALESCE((data->'value')::text,'') FROM session_records WHERE unique_id = $1 AND NOT is_deleted", {
      name: 'value', oid: 25, size: -1, values: null, bind: ['session-json-key', 'session-any-key', 'session-any-array-key', 'session-int-key', 'session-null-key', 'missing-any-key'],
      valuesByBind: new Map([
        ['session-json-key', ['{"role": "member"}']],
        ['session-any-key', ['{"count": 18446744073709551615, "role": "member"}']],
        ['session-any-array-key', ['["alpha", 18446744073709551615]']],
        ['session-int-key', ['123']], ['session-null-key', ['null']],
      ]),
    }],
    ["SELECT CASE WHEN jsonb_typeof(data->'expired_at') = 'number' THEN 'n:' || COALESCE(data->>'expired_at','') WHEN jsonb_typeof(data->'expired_at') = 'boolean' THEN 'b:' || CASE WHEN data->'expired_at' = 'true'::jsonb THEN '1' ELSE '0' END ELSE 's:' || COALESCE(data->>'expired_at','') END FROM session_records WHERE unique_id = $1 AND NOT is_deleted", {
      name: 'value', oid: 25, size: -1, values: null, bind: ['session-expiry-key', 'session-expiry-bool-key', 'session-number-rounding'],
      valuesByBind: new Map([['session-expiry-key', ['n:1900000000']], ['session-expiry-bool-key', ['b:1']], ['session-number-rounding', ['n:1900000000']]]),
    }],
    ["INSERT INTO session_records (unique_id, data, created_by) VALUES ($1, jsonb_build_object('value', $2::jsonb), 1) ON CONFLICT (unique_id) DO UPDATE SET data = COALESCE(data, '{}'::jsonb) || jsonb_build_object('value', $2::jsonb), updated_by = 1 RETURNING id", {
      name: 'id', oid: 20, size: 8, values: null,
      validateBinds: (values) => values.length === 2 && (
        (values[0] === 'session-set-str' && values[1] === '"hello"')
        || (values[0] === 'session-set-int' && values[1] === '123')
        || (values[0] === 'session-set-json' && values[1] === '{"role":"member"}')
        || (values[0] === 'session-set-msx' && values[1] === '{"count":2,"role":"admin"}')
        || (values[0] === 'session-set-msx-nil' && values[1] === 'null')
        || (values[0] === 'session-set-any' && values[1] === '{"name":"Ada","nested":[true,18446744073709551615]}')
        || (values[0] === 'session-set-any-array' && values[1] === '[false,{"id":9223372036854775807}]')
        || (values[0] === 'session-integer-rounding' && values[1] === '9007199254740993')
        || (values[0] === 'session-set-float' && values[1] === '1.25')
        || (values[0] === 'session-set-bool' && values[1] === 'true')
      ),
      valuesByBind: new Map([
        ['session-set-str', ['101']], ['session-set-int', ['102']], ['session-set-json', ['103']], ['session-set-any', ['111']],
        ['session-set-msx', ['115']], ['session-set-msx-nil', ['116']],
        ['session-set-any-array', ['113']], ['session-integer-rounding', ['114']],
        ['session-set-float', ['107']], ['session-set-bool', ['108']],
      ]),
    }],
    ["INSERT INTO session_records (unique_id, data, created_by) VALUES ($1, jsonb_build_object('value', $2::jsonb, 'expired_at', $3::bigint), 1) ON CONFLICT (unique_id) DO UPDATE SET data = COALESCE(data, '{}'::jsonb) || jsonb_build_object('value', $2::jsonb, 'expired_at', $3::bigint), updated_by = 1 RETURNING id", {
      name: 'id', oid: 20, size: 8, values: null,
      validateBinds: (values) => values.length === 3 && /^-?\d+$/.test(values[2]) && (
        (values[0] === 'session-fade-str' && values[1] === '"short-lived"')
        || (values[0] === 'session-fade-int' && values[1] === '321')
        || (values[0] === 'session-fade-json' && values[1] === '{"role":"temporary"}')
        || (values[0] === 'session-fade-msx' && values[1] === '{"role":"temporary"}')
        || (values[0] === 'session-fade-any' && values[1] === '{"name":"Ada","nested":[true,18446744073709551615]}')
        || (values[0] === 'session-fade-float' && values[1] === '2.5')
        || (values[0] === 'session-fade-bool' && values[1] === 'false')
      ),
      valuesByBind: new Map([
        ['session-fade-str', ['104']], ['session-fade-int', ['105']], ['session-fade-json', ['106']], ['session-fade-any', ['112']],
        ['session-fade-msx', ['117']],
        ['session-fade-float', ['109']], ['session-fade-bool', ['110']],
      ]),
    }],
    ["INSERT INTO session_records (unique_id, data) VALUES ($1, jsonb_build_object('value', 1)) ON CONFLICT (unique_id) DO UPDATE SET data = jsonb_merge(data, jsonb_build_object('value', COALESCE((data->>'value')::BIGINT + 1, 1))), updated_by = 1 RETURNING (data->>'value')::BIGINT", {
      name: 'value', oid: 20, size: 8, values: null, bind: ['session-counter'],
      valuesByBind: new Map([['session-counter', ['8']]]),
    }],
    [baseIndexCountQuery, {
      name: 'count', oid: 20, size: 8, values: null, bind: baseIndexNames,
      valuesByBind: new Map(baseIndexNames.map((name) => [name, ['0']])),
    }],
    [baseTriggerCountQuery, {
      name: 'count', oid: 20, size: 8, values: null,
      bind: ['sample_records__timestamp_changer', 'rollback_records__timestamp_changer'],
      valuesByBind: new Map([
        ['sample_records__timestamp_changer', ['0']],
        ['rollback_records__timestamp_changer', ['0']],
      ]),
    }],
    ["SELECT '[1,2,-3]'::text", { name: 'value', oid: 25, size: -1, values: ['[1,2,-3]'] }],
    ['SELECT $1::text AS json_values', { name: 'json_values', oid: 25, size: -1, values: ['[4,5]'], bind: ['[4,5]'] }],
    ["SELECT '[1,]'::text", { name: 'value', oid: 25, size: -1, values: ['[1,]'] }],
    ["SELECT '[7]'::text WHERE FALSE", { name: 'value', oid: 25, size: -1, values: null }],
    ['SELECT NULL::text', { name: 'value', oid: 25, size: -1, values: [null] }],
    ['SELECT NULL::text WHERE FALSE', { name: 'value', oid: 25, size: -1, values: null }],
    ['\nSELECT COUNT(*)\nFROM (\n\tSELECT value FROM int_samples ORDER BY value\n) count_sq0', { name: 'count', oid: 20, size: 8, values: ['3'] }],
    ['SELECT id FROM users WHERE unique_id = $1', {
      name: 'id', oid: 20, size: 8, values: null, bind: ['user-key', 'new-key'],
      valuesByBind: new Map([['user-key', ['7']], ['new-key', null]]),
    }],
    ['SELECT id FROM sample_records WHERE unique_id = $1', {
      name: 'id', oid: 20, size: 8, values: null,
      bind: ['record-key', 'new-upsert-key', 'base-new-key', 'mixed-insert-key', 'any-new-key', 'positive-upsert-key', 'zero-id-upsert-key'],
      valuesByBind: new Map([
        ['record-key', ['42']], ['new-upsert-key', null], ['base-new-key', null],
        ['mixed-insert-key', null], ['any-new-key', null], ['positive-upsert-key', null], ['zero-id-upsert-key', null],
      ]),
    }],
    ['SELECT COUNT(*) FROM sample_records WHERE id = $1', {
      name: 'count', oid: 20, size: 8, values: null, bindValues: [['42', '43', '44', '47']],
      valuesByBind: new Map([['42', ['1']], ['43', ['1']], ['44', ['0']], ['47', ['0']]]),
    }],
    ['SELECT COUNT(*) FROM users WHERE id = $1', { name: 'count', oid: 20, size: 8, values: ['1'], bind: ['7'] }],
    ['SELECT unique_id FROM users WHERE id = $1', { name: 'unique_id', oid: 25, size: -1, values: ['user-key'], bind: ['7'] }],
    ['SELECT COALESCE((SELECT id FROM users WHERE data->>$1 = $2 AND id <> $3 AND is_deleted = false LIMIT 1),0)', {
      name: 'value', oid: 20, size: 8, values: null, bind: ['office_mail', 'gmail'],
      validateBinds: (values) => values.length === 3 && values[2] === '9' && (
        (values[0] === 'office_mail' && values[1] === 'ada@corp.example')
        || (values[0] === 'gmail' && values[1] === 'taken@gmail.com')
      ),
      valuesByBind: new Map([['office_mail', ['0']], ['gmail', ['42']]]),
    }],
    ['SELECT COALESCE((SELECT COUNT(*) FROM information_schema.tables WHERE table_name = $1),0)', {
      name: 'count', oid: 20, size: 8, values: null,
      bind: ['known_table', 'missing_table', "missing' OR TRUE --"],
      valuesByBind: new Map([
        ['known_table', ['1']],
        ['missing_table', ['0']],
        ["missing' OR TRUE --", ['0']],
      ]),
    }],
    ['SELECT COALESCE((SELECT COUNT(*) FROM information_schema.views WHERE table_name = $1),0)', {
      name: 'count', oid: 20, size: 8, values: null,
      bind: ['known_view', 'known_table'],
      valuesByBind: new Map([
        ['known_view', ['1']],
        ['known_table', ['0']],
      ]),
    }],
    ["SELECT COALESCE(jsonb_agg(gotro_data.value ORDER BY gotro_data.ordinal), '[]'::jsonb)::text FROM (SELECT row_number() OVER () AS ordinal, to_jsonb(gotro_row) AS value FROM (SELECT 7::bigint AS id, 'alpha'::text AS name, true AS active UNION ALL SELECT 8, 'beta', false ORDER BY id) AS gotro_row) AS gotro_data", {
      name: 'json', oid: 25, size: -1,
      values: ['[{"active": true, "id": 7, "name": "alpha"}, {"active": false, "id": 8, "name": "beta"}]'],
    }],
    ["SELECT COALESCE((SELECT to_jsonb(gotro_row) FROM (SELECT 3.5::double precision AS score, ARRAY['a','b']::text[] AS tags) AS gotro_row LIMIT 1), '{}'::jsonb)::text", {
      name: 'json', oid: 25, size: -1,
      values: ['{"score": 3.5, "tags": ["a", "b"]}'],
    }],
    ["SELECT COALESCE((SELECT to_jsonb(gotro_row) FROM (SELECT 'ignored'::text AS name WHERE FALSE) AS gotro_row LIMIT 1), '{}'::jsonb)::text", {
      name: 'json', oid: 25, size: -1,
      values: ['{}'],
    }],
    ["SELECT COALESCE(jsonb_object_agg(COALESCE(gotro_data.value ->> convert_from(decode('6964', 'hex'), 'UTF8'), ''), gotro_data.value ORDER BY gotro_data.ordinal), '{}'::jsonb)::text FROM (SELECT row_number() OVER () AS ordinal, to_jsonb(gotro_row) AS value FROM (SELECT 'alpha'::text AS id, 7::bigint AS count UNION ALL SELECT 'alpha', 8 UNION ALL SELECT 'beta', 9 ORDER BY count) AS gotro_row) AS gotro_data", {
      name: 'json', oid: 25, size: -1,
      values: ['{"alpha": {"count": 8, "id": "alpha"}, "beta": {"count": 9, "id": "beta"}}'],
    }],
    ["SELECT COALESCE(jsonb_agg(gotro_data.value ORDER BY gotro_data.ordinal), '[]'::jsonb)::text FROM (SELECT row_number() OVER () AS ordinal, to_jsonb(gotro_row) AS value FROM (SELECT 4::bigint AS id, jsonb_build_object('enabled', true, 'n', 9007199254740993::numeric, 'decimal', 0.100000000000000005::numeric) AS meta UNION ALL SELECT 5, jsonb_build_object('enabled', false, 'n', 9007199254740993::numeric, 'decimal', 0.100000000000000005::numeric) ORDER BY id) AS gotro_row) AS gotro_data", {
      name: 'json', oid: 25, size: -1,
      values: ['[{"id": 4, "meta": {"enabled": true, "n": 9007199254740993, "decimal": 0.100000000000000005}}, {"id": 5, "meta": {"enabled": false, "n": 9007199254740993, "decimal": 0.100000000000000005}}]'],
    }],
    ["SELECT COALESCE(jsonb_agg(gotro_data.value ORDER BY gotro_data.ordinal), '[]'::jsonb)::text FROM (SELECT row_number() OVER () AS ordinal, to_jsonb(gotro_row) AS value FROM (SELECT $1::bigint AS id UNION ALL SELECT $1::bigint + 1 ORDER BY id) AS gotro_row) AS gotro_data", {
      name: 'json', oid: 25, size: -1, values: null, bind: ['7'],
      valuesByBind: new Map([['7', ['[{"id": 7}, {"id": 8}]']]]),
    }],
    ["SELECT COALESCE(jsonb_agg(gotro_data.value ORDER BY gotro_data.ordinal), '[]'::jsonb)::text FROM (SELECT row_number() OVER () AS ordinal, (SELECT COALESCE(json_agg(gotro_value.value ORDER BY gotro_value.ordinal), '[]'::json) FROM json_each(gotro_row.row_json) WITH ORDINALITY AS gotro_value(key, value, ordinal)) AS value FROM (SELECT row_to_json(gotro_source)::json AS row_json FROM (SELECT 2::bigint AS id, 'two'::text AS label UNION ALL SELECT 3, 'three' ORDER BY id) AS gotro_source) AS gotro_row) AS gotro_data", {
      name: 'json', oid: 25, size: -1, values: ['[[2, "two"], [3, "three"]]'],
    }],
    ["SELECT COALESCE((SELECT (SELECT COALESCE(json_agg(gotro_value.value ORDER BY gotro_value.ordinal), '[]'::json) FROM json_each(gotro_row.row_json) WITH ORDINALITY AS gotro_value(key, value, ordinal)) FROM (SELECT row_to_json(gotro_source)::json AS row_json FROM (SELECT $1::text AS name, $2::bigint AS count) AS gotro_source LIMIT 1) AS gotro_row), '[]'::json)::text", {
      name: 'json', oid: 25, size: -1, values: null, bind: ['first-row', '5'],
      valuesByBind: new Map([['first-row', ['["first-row", 5]']]]),
    }],
    ["SELECT COALESCE((SELECT (SELECT COALESCE(json_agg(gotro_value.value ORDER BY gotro_value.ordinal), '[]'::json) FROM json_each(gotro_row.row_json) WITH ORDINALITY AS gotro_value(key, value, ordinal)) FROM (SELECT row_to_json(gotro_source)::json AS row_json FROM (SELECT 'ignored'::text AS name WHERE FALSE) AS gotro_source LIMIT 1) AS gotro_row), '[]'::json)::text", {
      name: 'json', oid: 25, size: -1, values: ['[]'],
    }],
    ["SELECT COALESCE(jsonb_agg(gotro_data.value ORDER BY gotro_data.ordinal), '[]'::jsonb)::text FROM (SELECT row_number() OVER () AS ordinal, (SELECT COALESCE(json_agg(gotro_value.value ORDER BY gotro_value.ordinal), '[]'::json) FROM json_each(gotro_row.row_json) WITH ORDINALITY AS gotro_value(key, value, ordinal)) AS value FROM (SELECT row_to_json(gotro_source)::json AS row_json FROM (SELECT 'ignored'::text AS name WHERE FALSE) AS gotro_source) AS gotro_row) AS gotro_data", {
      name: 'json', oid: 25, size: -1, values: ['[]'],
    }],
    ["SELECT COALESCE(jsonb_agg(gotro_data.value ORDER BY gotro_data.ordinal), '[]'::jsonb)::text FROM (SELECT row_number() OVER () AS ordinal, to_jsonb(gotro_row) AS value FROM (SELECT 'ignored'::text AS name WHERE FALSE) AS gotro_row) AS gotro_data", {
      name: 'json', oid: 25, size: -1, values: ['[]'],
    }],
    ["SELECT COALESCE((SELECT to_jsonb(gotro_row) FROM (SELECT $1::text AS name, $2::boolean AS active) AS gotro_row LIMIT 1), '{}'::jsonb)::text", {
      name: 'json', oid: 25, size: -1, values: null,
      bindValues: [['bound'], ['true', 't']],
      valuesByBind: new Map([['bound', ['{"active": true, "name": "bound"}']]]),
    }],
    ["SELECT COALESCE(jsonb_object_agg(COALESCE(gotro_data.value ->> convert_from(decode('6964', 'hex'), 'UTF8'), ''), gotro_data.value ORDER BY gotro_data.ordinal), '{}'::jsonb)::text FROM (SELECT row_number() OVER () AS ordinal, to_jsonb(gotro_row) AS value FROM (SELECT $1::text AS id, $2::bigint AS count) AS gotro_row) AS gotro_data", {
      name: 'json', oid: 25, size: -1, values: null,
      bindValues: [['gamma'], ['11']],
      valuesByBind: new Map([['gamma', ['{"gamma": {"count": 11, "id": "gamma"}}']]]),
    }],
    ["SELECT COALESCE(jsonb_object_agg(gotro_data.key, gotro_data.value ORDER BY gotro_data.ordinal), '{}'::jsonb)::text FROM (SELECT row_number() OVER () AS ordinal, COALESCE(gotro_key.value #>> '{}', '') AS key, (SELECT COALESCE(json_agg(gotro_value.value ORDER BY gotro_value.ordinal), '[]'::json) FROM json_each(gotro_row.row_json) WITH ORDINALITY AS gotro_value(key, value, ordinal) WHERE gotro_value.ordinal >= 1) AS value FROM (SELECT row_to_json(gotro_source)::json AS row_json FROM (SELECT 'first'::text AS id, 'shared'::text AS label, 7::bigint AS count UNION ALL SELECT 'last', 'shared', 8 ORDER BY id) AS gotro_source) AS gotro_row CROSS JOIN LATERAL json_each(gotro_row.row_json) WITH ORDINALITY AS gotro_key(key, value, ordinal) WHERE gotro_key.ordinal - 1 = 1) AS gotro_data", {
      name: 'json', oid: 25, size: -1, values: ['{"shared": ["last", "shared", 8]}'],
    }],
    ["SELECT COALESCE(jsonb_object_agg(gotro_data.key, gotro_data.value ORDER BY gotro_data.ordinal), '{}'::jsonb)::text FROM (SELECT row_number() OVER () AS ordinal, COALESCE(gotro_key.value #>> '{}', '') AS key, (SELECT COALESCE(json_agg(gotro_value.value ORDER BY gotro_value.ordinal), '[]'::json) FROM json_each(gotro_row.row_json) WITH ORDINALITY AS gotro_value(key, value, ordinal) WHERE gotro_value.ordinal >= 2) AS value FROM (SELECT row_to_json(gotro_source)::json AS row_json FROM (SELECT $1::text AS id, 'payload'::text AS label, $2::bigint AS count) AS gotro_source) AS gotro_row CROSS JOIN LATERAL json_each(gotro_row.row_json) WITH ORDINALITY AS gotro_key(key, value, ordinal) WHERE gotro_key.ordinal - 1 = 0) AS gotro_data", {
      name: 'json', oid: 25, size: -1, values: null, bind: ['bound-key', '12'],
      valuesByBind: new Map([['bound-key', ['{"bound-key": ["payload", 12]}']]]),
    }],
    [sequenceSelect, { name: 'value', oid: 20, size: 8, values: ['43'] }],
  ]);
  const rowBaseColumns = [
    { name: 'id', oid: 20, size: 8 },
    { name: 'unique_id', oid: 25, size: -1 },
    { name: 'created_at', oid: 1184, size: 8 },
    { name: 'updated_at', oid: 1184, size: 8 },
    { name: 'deleted_at', oid: 1184, size: 8 },
    { name: 'restored_at', oid: 1184, size: 8 },
    { name: 'modified_at', oid: 1184, size: 8 },
    { name: 'created_by', oid: 20, size: 8 },
    { name: 'updated_by', oid: 20, size: 8 },
    { name: 'deleted_by', oid: 20, size: 8 },
    { name: 'restored_by', oid: 20, size: 8 },
    { name: 'is_deleted', oid: 16, size: 1 },
    { name: 'data_json', oid: 25, size: -1 },
  ];
  const tupleQueries = new Map([
    ["SELECT 17::bigint AS integer_value, 'seventeen'::text AS text_value", {
      columns: [{ name: 'integer_value', oid: 20, size: 8 }, { name: 'text_value', oid: 25, size: -1 }],
      values: ['17', 'seventeen'],
    }],
    ['SELECT $1::bigint AS integer_value, $2::text AS text_value', {
      columns: [{ name: 'integer_value', oid: 20, size: 8 }, { name: 'text_value', oid: 25, size: -1 }],
      values: ['73', 'seventy three'], bind: ['73', 'seventy three'],
    }],
    ["SELECT 'forty two'::text AS text_value, 42::bigint AS integer_value", {
      columns: [{ name: 'text_value', oid: 25, size: -1 }, { name: 'integer_value', oid: 20, size: 8 }],
      values: ['forty two', '42'],
    }],
    ['SELECT $1::text AS text_value, $2::bigint AS integer_value', {
      columns: [{ name: 'text_value', oid: 25, size: -1 }, { name: 'integer_value', oid: 20, size: 8 }],
      values: ['seventy three', '73'], bind: ['seventy three', '73'],
    }],
    ["SELECT 'first'::text AS first_value, 'second'::text AS second_value", {
      columns: [{ name: 'first_value', oid: 25, size: -1 }, { name: 'second_value', oid: 25, size: -1 }],
      values: ['first', 'second'],
    }],
    ['SELECT COALESCE(data::text,\'\'), COALESCE(unique_id,\'\'), is_deleted FROM sample_records WHERE id = $1', {
      columns: [{ name: 'data_json', oid: 25, size: -1 }, { name: 'unique_id', oid: 25, size: -1 }, { name: 'is_deleted', oid: 16, size: 1 }],
      values: ['{"name":"Ada"}', 'record-key', 't'], bind: ['42'],
    }],
    ['SELECT COALESCE(data::text,\'\'), id, is_deleted FROM sample_records WHERE unique_id = $1', {
      columns: [{ name: 'data_json', oid: 25, size: -1 }, { name: 'id', oid: 20, size: 8 }, { name: 'is_deleted', oid: 16, size: 1 }],
      values: ['{"name":"Ada"}', '42', 't'], bind: ['record-key'],
    }],
    ['SELECT id, unique_id, created_at, updated_at, deleted_at, restored_at, modified_at, created_by, updated_by, deleted_by, restored_by, is_deleted, COALESCE(data::text,\'\') FROM sample_records WHERE id = $1', {
      columns: [
        { name: 'id', oid: 20, size: 8 },
        { name: 'unique_id', oid: 25, size: -1 },
        { name: 'created_at', oid: 1184, size: 8 },
        { name: 'updated_at', oid: 1184, size: 8 },
        { name: 'deleted_at', oid: 1184, size: 8 },
        { name: 'restored_at', oid: 1184, size: 8 },
        { name: 'modified_at', oid: 1184, size: 8 },
        { name: 'created_by', oid: 20, size: 8 },
        { name: 'updated_by', oid: 20, size: 8 },
        { name: 'deleted_by', oid: 20, size: 8 },
        { name: 'restored_by', oid: 20, size: 8 },
        { name: 'is_deleted', oid: 16, size: 1 },
        { name: 'data_json', oid: 25, size: -1 },
      ],
      values: ['42', 'record-key', '2024-01-02 03:04:05.123456+00', null, '2024-01-03 00:00:00+00', null, '2024-01-04 00:00:00+00', '11', null, '7', null, 't', '{"name":"Ada"}'],
      bind: ['42'],
    }],
    ['SELECT id, unique_id, created_at, updated_at, deleted_at, restored_at, modified_at, created_by, updated_by, deleted_by, restored_by, is_deleted, COALESCE(data::text,\'\') FROM sample_records WHERE unique_id = $1', {
      columns: [
        { name: 'id', oid: 20, size: 8 },
        { name: 'unique_id', oid: 25, size: -1 },
        { name: 'created_at', oid: 1184, size: 8 },
        { name: 'updated_at', oid: 1184, size: 8 },
        { name: 'deleted_at', oid: 1184, size: 8 },
        { name: 'restored_at', oid: 1184, size: 8 },
        { name: 'modified_at', oid: 1184, size: 8 },
        { name: 'created_by', oid: 20, size: 8 },
        { name: 'updated_by', oid: 20, size: 8 },
        { name: 'deleted_by', oid: 20, size: 8 },
        { name: 'restored_by', oid: 20, size: 8 },
        { name: 'is_deleted', oid: 16, size: 1 },
        { name: 'data_json', oid: 25, size: -1 },
      ],
      values: ['42', 'record-key', '2024-01-02 03:04:05.123456+00', null, '2024-01-03 00:00:00+00', null, '2024-01-04 00:00:00+00', '11', null, '7', null, 't', '{"name":"Ada"}'],
      bind: ['record-key'],
    }],
    ['SELECT id, unique_id, created_at, updated_at, deleted_at, restored_at, modified_at, created_by, updated_by, deleted_by, restored_by, is_deleted, COALESCE(data::text,\'\') FROM row_records WHERE id = $1', {
      columns: rowBaseColumns,
      values: ['42', 'row-key', '2024-01-02 03:04:05.123456+00', null, '2024-01-03 00:00:00+00', null, '2024-01-04 00:00:00+00', '11', null, '7', null, 't', '{"name":"Ada"}'],
      bind: ['42'],
    }],
    ['SELECT id, unique_id, created_at, updated_at, deleted_at, restored_at, modified_at, created_by, updated_by, deleted_by, restored_by, is_deleted, COALESCE(data::text,\'\') FROM missing_records WHERE id = $1', {
      columns: rowBaseColumns, values: null, bind: ['404'],
    }],
    ['SELECT id, unique_id, created_at, updated_at, deleted_at, restored_at, modified_at, created_by, updated_by, deleted_by, restored_by, is_deleted, COALESCE(data::text,\'\') FROM row_records WHERE unique_id = $1', {
      columns: rowBaseColumns,
      values: ['42', 'row-key', '2024-01-02 03:04:05.123456+00', null, '2024-01-03 00:00:00+00', null, '2024-01-04 00:00:00+00', '11', null, '7', null, 't', '{"name":"Ada"}'],
      bind: ['row-key'],
    }],
    ['SELECT id, unique_id, created_at, updated_at, deleted_at, restored_at, modified_at, created_by, updated_by, deleted_by, restored_by, is_deleted, COALESCE(data::text,\'\') FROM missing_records WHERE unique_id = $1', {
      columns: rowBaseColumns, values: null, bind: ['missing-key'],
    }],
    ['SELECT $1::text AS first_value, $2::text AS second_value', {
      columns: [{ name: 'first_value', oid: 25, size: -1 }, { name: 'second_value', oid: 25, size: -1 }],
      values: ['alpha', 'beta'], bind: ['alpha', 'beta'],
    }],
    ['SELECT $1::bigint AS integer_key, $2::bigint AS integer_value', {
      columns: [{ name: 'integer_key', oid: 20, size: 8 }, { name: 'integer_value', oid: 20, size: 8 }],
      values: ['73', '89'], bind: ['73', '89'],
    }],
    ['SELECT NULL::bigint AS integer_key, 9::bigint AS integer_value', {
      columns: [{ name: 'integer_key', oid: 20, size: 8 }, { name: 'integer_value', oid: 20, size: 8 }],
      values: [null, '9'],
    }],
    ['SELECT 1::bigint AS integer_key, NULL::text AS text_value', {
      columns: [{ name: 'integer_key', oid: 20, size: 8 }, { name: 'text_value', oid: 25, size: -1 }],
      values: ['1', null],
    }],
    ["SELECT NULL::text AS first_value, 'one'::text AS second_value", {
      columns: [{ name: 'first_value', oid: 25, size: -1 }, { name: 'second_value', oid: 25, size: -1 }],
      values: [null, 'one'],
    }],
    ['SELECT NULL::text AS text_value, 9::bigint AS integer_value', {
      columns: [{ name: 'text_value', oid: 25, size: -1 }, { name: 'integer_value', oid: 20, size: 8 }],
      values: [null, '9'],
    }],
    ["SELECT 'first'::text AS first_value, 'second'::text AS second_value WHERE FALSE", {
      columns: [{ name: 'first_value', oid: 25, size: -1 }, { name: 'second_value', oid: 25, size: -1 }],
      values: null,
    }],
    ["SELECT 1::bigint AS integer_value, 'one'::text AS text_value, 2::bigint AS extra_value", {
      columns: [
        { name: 'integer_value', oid: 20, size: 8 },
        { name: 'text_value', oid: 25, size: -1 },
        { name: 'extra_value', oid: 20, size: 8 },
      ],
      values: ['1', 'one', '2'],
    }],
    ['SELECT $1::bigint[] AS int64_values, $2::integer[] AS int32_values, $3::float8[] AS float64_values, $4::real[] AS float32_values, $5::boolean[] AS bool_values, $6::text[] AS string_values, $7::bytea[] AS byte_values', {
      columns: [
        { name: 'int64_values', oid: 1016, size: -1 },
        { name: 'int32_values', oid: 1007, size: -1 },
        { name: 'float64_values', oid: 1022, size: -1 },
        { name: 'float32_values', oid: 1021, size: -1 },
        { name: 'bool_values', oid: 1000, size: -1 },
        { name: 'string_values', oid: 1009, size: -1 },
        { name: 'byte_values', oid: 1001, size: -1 },
      ],
      values: [
        '{0,-7,9223372036854775807}',
        '{0,-7,2147483647}',
        '{0,1.5,-2.25}',
        '{0,1.5,-2.25}',
        '{t,f}',
        '{"","NULL","a,b","a\\"b","a\\\\b"," leading "}',
        '{"\\\\x","\\\\x0001ff"}',
      ],
      bind: [
        '{0,-7,9223372036854775807}',
        '{0,-7,2147483647}',
        '{0,1.5,-2.25}',
        '{0,1.5,-2.25}',
        '{t,f}',
        '{"","NULL","a,b","a\\"b","a\\\\b"," leading "}',
        '{"\\\\x","\\\\x0001ff"}',
      ],
    }],
  ]);
  const multiRowQueries = new Map([
    ['SELECT value FROM numeric_samples ORDER BY position', {
      name: 'value', oid: 1700, size: -1,
      rows: [['2.750'], ['-999.00']],
    }],
    ['SELECT value FROM int_samples ORDER BY value', {
      name: 'value', oid: 20, size: 8, rows: [['-3'], ['0'], ['17']],
    }],
    ['SELECT value FROM text_samples ORDER BY value', {
      name: 'value', oid: 25, size: -1, rows: [['alpha'], ['beta']],
    }],
    ['SELECT value FROM int_count_samples ORDER BY value', {
      name: 'value', oid: 20, size: 8, rows: [['-1'], ['2'], ['2'], ['2']],
    }],
    ['SELECT value FROM text_count_samples ORDER BY value', {
      name: 'value', oid: 25, size: -1, rows: [['alpha'], ['alpha'], ['beta'], ['beta']],
    }],
    ['SELECT value FROM int_set_null_samples ORDER BY position', {
      name: 'value', oid: 20, size: 8, rows: [['17'], [null]],
    }],
    ['SELECT value FROM string_set_null_samples ORDER BY position', {
      name: 'value', oid: 25, size: -1, rows: [['alpha'], [null]],
    }],
    ['SELECT key_value, value FROM int_int_map_samples ORDER BY position', {
      columns: [{ name: 'key_value', oid: 20, size: 8 }, { name: 'value', oid: 20, size: 8 }],
      rows: [['1', '2'], ['1', '3'], ['2', '4']],
    }],
    ['SELECT key_value, value FROM int_text_map_samples ORDER BY position', {
      columns: [{ name: 'key_value', oid: 20, size: 8 }, { name: 'value', oid: 25, size: -1 }],
      rows: [['7', 'first'], ['7', 'last']],
    }],
    ['SELECT key_value, value FROM text_text_map_samples ORDER BY position', {
      columns: [{ name: 'key_value', oid: 25, size: -1 }, { name: 'value', oid: 25, size: -1 }],
      rows: [['alpha', 'one'], ['alpha', 'two'], ['beta', 'three']],
    }],
    ['SELECT key_value, value FROM text_int_map_samples ORDER BY position', {
      columns: [{ name: 'key_value', oid: 25, size: -1 }, { name: 'value', oid: 20, size: 8 }],
      rows: [['alpha', '1'], ['alpha', '2'], ['beta', '3']],
    }],
  ]);
  const scalarRowDescription = (scalar) => {
    const columns = scalar.columns ?? [scalar];
    const body = Buffer.alloc(2 + columns.reduce((size, column) => size + Buffer.byteLength(column.name) + 1 + 18, 0));
    let offset = 0;
    body.writeInt16BE(columns.length, offset); offset += 2;
    for (const column of columns) {
      const name = Buffer.from(`${column.name}\0`);
      name.copy(body, offset); offset += name.length;
      body.writeUInt32BE(0, offset); offset += 4;
      body.writeInt16BE(0, offset); offset += 2;
      body.writeUInt32BE(column.oid, offset); offset += 4;
      body.writeInt16BE(column.size, offset); offset += 2;
      body.writeInt32BE(-1, offset); offset += 4;
      body.writeInt16BE(0, offset); offset += 2;
    }
    return message('T', body);
  };
  const scalarDataRow = (values) => {
    const body = Buffer.alloc(2 + values.reduce((size, value) => size + 4 + (value === null ? 0 : Buffer.byteLength(value)), 0));
    body.writeInt16BE(values.length, 0);
    let offset = 2;
    for (const value of values) {
      if (value === null) {
        body.writeInt32BE(-1, offset); offset += 4;
        continue;
      }
      const bytes = Buffer.from(value);
      body.writeInt32BE(bytes.length, offset); offset += 4;
      bytes.copy(body, offset); offset += bytes.length;
    }
    return message('D', body);
  };
  const queryParamsIntegrationResult = (query) => {
    if (!query.includes('-- queryparams-integration:10:2')) return null;
    if (query.includes('-- queryparams-integration:10:2_Count')) {
      return { name: 'value', oid: 20, size: 8, values: ['7'] };
    }
    return {
      name: 'value', oid: 25, size: -1,
      values: ['[{"id":"42","name":"Ada"},{"id":"43","name":"Grace"}]'],
    };
  };
  const readBindValues = (body) => {
    const portalEnd = body.indexOf(0);
    const statementEnd = body.indexOf(0, portalEnd + 1);
    let offset = statementEnd + 1;
    const formatCount = body.readInt16BE(offset); offset += 2 + 2 * formatCount;
    const parameterCount = body.readInt16BE(offset); offset += 2;
    const values = [];
    for (let index = 0; index < parameterCount; index++) {
      const length = body.readInt32BE(offset); offset += 4;
      if (length < 0) values.push(null);
      else {
        values.push(body.subarray(offset, offset + length).toString('utf8'));
        offset += length;
      }
    }
    return values;
  };
  const server = net.createServer((socket) => {
    sockets.add(socket);
    socket.once('close', () => sockets.delete(socket));
    let pending = Buffer.alloc(0);
    let started = false;
    let currentQuery = '';
    let currentBindValues = [];
    let transactionStatus = 'I';
    const preparedQueries = new Map();
    socket.on('data', (chunk) => {
      pending = Buffer.concat([pending, chunk]);
      if (!started) {
        if (pending.length < 8) return;
        let startupLength = pending.readInt32BE(0);
        if (startupLength === 8 && pending.readInt32BE(4) === 80877103) {
          counts.sslRequest++;
          counts.sslRefusal++;
          pending = pending.subarray(8);
          socket.write(Buffer.from('N'));
          if (pending.length < 8) return;
          startupLength = pending.readInt32BE(0);
        }
        if (startupLength < 8 || startupLength > 1048576) {
          serverError = new Error('invalid PostgreSQL startup message length');
          socket.destroy();
          return;
        }
        if (pending.length < startupLength) return;
        const startup = pending.subarray(0, startupLength);
        if (startup.readInt32BE(4) !== 196608
            || !startup.includes(Buffer.from('user\0gotro\0'))
            || !startup.includes(Buffer.from('database\0gotro\0'))) {
          serverError = new Error('unexpected PostgreSQL startup parameters');
          socket.destroy();
          return;
        }
        counts.startup++;
        pending = pending.subarray(startupLength);
        started = true;
        socket.write(authAndReady);
      }
      while (pending.length >= 5) {
        const length = pending.readInt32BE(1);
        if (length < 4 || length > 67108864) {
          serverError = new Error('invalid PostgreSQL frontend message length');
          socket.destroy();
          return;
        }
        if (pending.length < 1 + length) return;
        const kind = String.fromCharCode(pending[0]);
        const body = pending.subarray(5, 1 + length);
        pending = pending.subarray(1 + length);
        if (kind === 'P') {
          const statementNameEnd = body.indexOf(0);
          const statementName = body.subarray(0, statementNameEnd).toString('utf8');
          const queryStart = statementNameEnd + 1;
          const queryEnd = body.indexOf(0, queryStart);
          currentQuery = body.subarray(queryStart, queryEnd).toString('utf8');
          if (currentQuery !== 'SELECT $1::bigint AS answer, $2::float8 AS ratio, $3::float8 AS positive_infinity, $4::float8 AS negative_infinity, $5::float8 AS nan, 18446744073709551615::numeric AS uint_max, -1::numeric AS negative_uint, 18446744073709551616::numeric AS uint_overflow, NULL::numeric AS null_uint, $6::numeric AS bound_uint64, 9223372036854775807::numeric AS int64_max, -9223372036854775808::numeric AS int64_min, 9223372036854775808::numeric AS int64_overflow, NULL::numeric AS null_int64, DATE \'1970-01-01\' AS epoch_date, DATE \'2024-02-29\' AS leap_day, NULL::date AS null_date, \'not-a-date\'::text AS invalid_date, \'0000-01-01\'::text AS year_zero_date, TIMESTAMPTZ \'2024-02-29 12:34:56.123456+02:30\' AS timestamp_offset, UUID \'00112233-4455-6677-8899-aabbccddeeff\' AS uuid_value, NULL::uuid AS null_uuid, ARRAY[\'alpha\', \'NULL\', NULL, \'\']::text[] AS text_array, ARRAY[1,-2,3]::bigint[] AS integer_array, ARRAY[true,false]::boolean[] AS boolean_array, ARRAY[1.25::float8,-2.5::float8,\'Infinity\'::float8,\'NaN\'::float8]::float8[] AS float_array, 12345678901234567890123456789012345678901234567890.0012300::numeric AS numeric_wide, -9876543210987654321098765432109876543210.012300::numeric AS numeric_negative, NULL::numeric AS numeric_null, \'NaN\'::numeric AS numeric_nan, \'Infinity\'::numeric AS numeric_positive_infinity, \'-Infinity\'::numeric AS numeric_negative_infinity'
              && !scalarQueries.has(currentQuery)
              && !tupleQueries.has(currentQuery)
              && !multiRowQueries.has(currentQuery)
              && !queryParamsIntegrationResult(currentQuery)
              && !isInitTrigger(currentQuery)
              && !isInitFunction(currentQuery)
              && !mutationQueries.has(currentQuery)
              && baseTableDdlTag(currentQuery) === null
              && !renameQueries.has(currentQuery)
              && currentQuery !== dynamicCrudWriteFailureQuery
              && currentQuery !== sequenceAlter
              && !['BEGIN', 'COMMIT', 'ROLLBACK'].includes(currentQuery)) {
            serverError = new Error('PostgreSQL peer received an unexpected prepared statement');
            socket.destroy();
            return;
          }
          preparedQueries.set(statementName, currentQuery);
          counts.parse++;
          socket.write(message('1'));
        } else if (kind === 'B') {
          const portalNameEnd = body.indexOf(0);
          const statementNameStart = portalNameEnd + 1;
          const statementNameEnd = body.indexOf(0, statementNameStart);
          const statementName = body.subarray(statementNameStart, statementNameEnd).toString('utf8');
          currentQuery = preparedQueries.get(statementName) ?? currentQuery;
          currentBindValues = readBindValues(body);
          if (currentQuery.startsWith('SELECT $1::bigint AS answer')
              && (!body.includes(Buffer.from('42')) || !body.includes(Buffer.from('1.25'))
              || !body.includes(Buffer.from('Infinity')) || !body.includes(Buffer.from('-Infinity'))
              || !body.includes(Buffer.from('NaN')) || !body.includes(Buffer.from('18446744073709551615')))) {
            serverError = new Error('PostgreSQL peer received an unexpected bind value');
            socket.destroy();
            return;
          }
          const scalar = scalarQueries.get(currentQuery);
          const tuple = tupleQueries.get(currentQuery);
          if (scalar?.validateBinds && !scalar.validateBinds(currentBindValues)) {
            serverError = new Error('PostgreSQL peer received unexpected scalar bind values');
            socket.destroy();
            return;
          }
          if (scalar?.bindValues && (currentBindValues.length !== scalar.bindValues.length
              || !scalar.bindValues.every((candidates, index) => candidates.includes(currentBindValues[index])))) {
            serverError = new Error('PostgreSQL peer received unexpected scalar bind values');
            socket.destroy();
            return;
          }
          if (scalar?.bind && !scalar.bind.some((value) => body.includes(Buffer.from(value)))) {
            serverError = new Error(`PostgreSQL peer received an unexpected scalar bind value for ${currentQuery}`);
            socket.destroy();
            return;
          }
          if (tuple?.bind && !tuple.bind.every((value) => body.includes(Buffer.from(value)))) {
            serverError = new Error('PostgreSQL peer received an unexpected tuple bind value');
            socket.destroy();
            return;
          }
          const mutation = mutationQueries.get(currentQuery);
          if (mutation && (mutation.validateBinds
              ? !mutation.validateBinds(currentBindValues)
              : currentBindValues.length !== mutation.bindValues.length
                || !mutation.bindValues.every((candidates, index) => candidates.includes(currentBindValues[index])))) {
            serverError = new Error('PostgreSQL peer received an unexpected record mutation bind value');
            socket.destroy();
            return;
          }
          counts.bind++;
          socket.write(message('2'));
        } else if (kind === 'D') {
          counts.describe++;
          const scalar = scalarQueries.get(currentQuery);
          const tuple = tupleQueries.get(currentQuery);
          const multiRows = multiRowQueries.get(currentQuery);
          const queryParamsResult = queryParamsIntegrationResult(currentQuery);
          socket.write(['BEGIN', 'COMMIT', 'ROLLBACK', sequenceAlter].includes(currentQuery)
            || isInitTrigger(currentQuery)
            || isInitFunction(currentQuery)
            || mutationQueries.has(currentQuery)
            || baseTableDdlTag(currentQuery) !== null
            || renameQueries.has(currentQuery)
            ? message('n')
            : scalar ? scalarRowDescription(scalar)
            : tuple ? scalarRowDescription(tuple)
            : queryParamsResult ? scalarRowDescription(queryParamsResult)
            : multiRows ? scalarRowDescription(multiRows) : rowDescription);
        } else if (kind === 'E') {
          counts.execute++;
          if (currentQuery === 'BEGIN') transactionStatus = 'T';
          else if (currentQuery === 'COMMIT' || currentQuery === 'ROLLBACK') transactionStatus = 'I';
          if (['BEGIN', 'COMMIT', 'ROLLBACK'].includes(currentQuery)) {
            socket.write(message('C', Buffer.from(`${currentQuery}\0`)));
          } else if (currentQuery === dynamicCrudWriteFailureQuery) {
            socket.write(message('E', Buffer.from('SERROR\0C23505\0Mdynamic CRUD rejected by test peer\0\0')));
          } else if (currentQuery === renameFailureQuery) {
            transactionStatus = 'E';
            socket.write(message('E', Buffer.from('SERROR\0C42501\0Mrename denied by test peer\0\0')));
          } else if (currentQuery === baseTableIndexFailureQuery) {
            transactionStatus = 'E';
            socket.write(message('E', Buffer.from('SERROR\0C42501\0Mbase table index denied by test peer\0\0')));
          } else if (currentQuery === sequenceAlter) {
            socket.write(message('C', Buffer.from('ALTER SEQUENCE\0')));
          } else if (isInitTrigger(currentQuery)) {
            socket.write(message('C', Buffer.from('CREATE FUNCTION\0')));
          } else if (isInitFunction(currentQuery)) {
            socket.write(message('C', Buffer.from('CREATE FUNCTION\0')));
          } else if (mutationQueries.has(currentQuery)) {
            const mutation = mutationQueries.get(currentQuery);
            const completion = mutation.commandCompleteByBind?.get(currentBindValues[currentBindValues.length - 1])
              ?? mutation.commandComplete;
            socket.write(message('C', Buffer.from(`${completion}\0`)));
          } else if (renameQueries.has(currentQuery)) {
            socket.write(message('C', Buffer.from(`${renameQueries.get(currentQuery)}\0`)));
          } else if (baseTableDdlTag(currentQuery) !== null) {
            if (currentQuery.startsWith('CREATE TABLE IF NOT EXISTS sample_records (')) baseTableCreateCalls++;
            if (currentQuery.startsWith('CREATE TABLE IF NOT EXISTS rollback_records (')) rollbackBaseTableCreateCalls++;
            socket.write(message('C', Buffer.from(`${baseTableDdlTag(currentQuery)}\0`)));
          } else {
            const scalar = scalarQueries.get(currentQuery);
            const tuple = tupleQueries.get(currentQuery);
            const multiRows = multiRowQueries.get(currentQuery);
            const queryParamsResult = queryParamsIntegrationResult(currentQuery);
            if (multiRows) {
              const rows = multiRows.rows.map((values) => scalarDataRow(values));
              rows.push(message('C', Buffer.from(`SELECT ${multiRows.rows.length}\0`)));
              socket.write(Buffer.concat(rows));
            } else if (scalar) {
              let values = scalar.valuesByBind
                ? scalar.valuesByBind.get(currentBindValues[0]) ?? null
                : scalar.values;
              const indexName = currentBindValues[0] ?? '';
              if ((baseTableCreateCalls > 1 && indexName.includes('sample_records'))
                  || (rollbackBaseTableCreateCalls > 1 && indexName.includes('rollback_records'))) {
                values = ['1'];
              }
              socket.write(values === null
                ? noRowsCommandComplete
                : Buffer.concat([scalarDataRow(values), commandComplete]));
            } else if (tuple) {
              socket.write(tuple.values === null
                ? noRowsCommandComplete
                : Buffer.concat([scalarDataRow(tuple.values), commandComplete]));
            } else if (queryParamsResult) {
              socket.write(Buffer.concat([scalarDataRow(queryParamsResult.values), commandComplete]));
            } else {
              socket.write(Buffer.concat([dataRow, commandComplete]));
            }
          }
        } else if (kind === 'S') {
          counts.sync++;
          socket.write(message('Z', Buffer.from(transactionStatus)));
        } else if (kind !== 'X') {
          serverError = new Error(`unexpected PostgreSQL frontend message ${kind}`);
          socket.destroy();
          return;
        }
      }
    });
  });
  await new Promise((resolve, reject) => {
    server.once('error', reject);
    server.listen(0, '127.0.0.1', resolve);
  });
  const port = server.address().port;
  const tlsServer = net.createServer((socket) => {
    sockets.add(socket);
    socket.once('close', () => sockets.delete(socket));
    socket.once('error', (error) => {
      if (error.code !== 'ECONNRESET' && error.code !== 'EPIPE') serverError ??= error;
    });
    let pending = Buffer.alloc(0);
    const onPlainData = (chunk) => {
      pending = Buffer.concat([pending, chunk]);
      if (pending.length < 8) return;
      if (pending.length !== 8 || pending.readInt32BE(0) !== 8 || pending.readInt32BE(4) !== 80877103) {
        serverError = new Error('PostgreSQL TLS peer received an invalid SSLRequest');
        socket.destroy();
        return;
      }
      tlsCounts.sslRequest++;
      socket.off('data', onPlainData);
      socket.write(Buffer.from('S'));

      const secureContext = tlsCounts.sslRequest % 2 === 1 ? tls13Context : tls12Context;
      const secured = new nodeTls.TLSSocket(socket, { isServer: true, secureContext });
      sockets.add(secured);
      secured.once('close', () => sockets.delete(secured));
      secured.once('secure', () => {
        if (secured.getProtocol() === 'TLSv1.2') tlsCounts.tls12++;
        if (secured.getProtocol() === 'TLSv1.3') tlsCounts.tls13++;
      });
      let startup = Buffer.alloc(0);
      let started = false;
      let handshakeCounted = false;
      secured.on('data', (chunk) => {
        if (!handshakeCounted) {
          handshakeCounted = true;
          tlsCounts.handshake++;
        }
        if (!started) {
          startup = Buffer.concat([startup, chunk]);
          if (startup.length < 4) return;
          const length = startup.readInt32BE(0);
          if (length < 8 || length > 1048576) {
            serverError = new Error('PostgreSQL TLS peer received an invalid startup message');
            secured.destroy();
            return;
          }
          if (startup.length < length) return;
          const packet = startup.subarray(0, length);
          if (packet.readInt32BE(4) !== 196608
              || !packet.includes(Buffer.from('user\0gotro\0'))
              || !packet.includes(Buffer.from('database\0gotro\0'))) {
            serverError = new Error('PostgreSQL TLS peer received unexpected startup parameters');
            secured.destroy();
            return;
          }
          started = true;
          tlsCounts.startup++;
          secured.write(authAndReady);
          return;
        }
        if (chunk.length > 0 && chunk[0] !== 'X'.charCodeAt(0)) {
          serverError = new Error('PostgreSQL TLS peer received an unexpected frontend message');
          secured.destroy();
        }
      });
      secured.once('error', (error) => {
        if (error.code !== 'ECONNRESET' && error.code !== 'EPIPE') serverError ??= error;
      });
    };
    socket.on('data', onPlainData);
  });
  await new Promise((resolve, reject) => {
    tlsServer.once('error', reject);
    tlsServer.listen(0, '127.0.0.1', resolve);
  });
  const tlsPort = tlsServer.address().port;
  const allowServer = net.createServer((socket) => {
    sockets.add(socket);
    socket.once('close', () => sockets.delete(socket));
    socket.once('error', (error) => {
      if (error.code !== 'ECONNRESET' && error.code !== 'EPIPE') allowServerError ??= error;
    });
    allowCounts.connections++;
    const firstAttempt = allowCounts.connections === 1;
    let pending = Buffer.alloc(0);
    const onPlainData = (chunk) => {
      pending = Buffer.concat([pending, chunk]);
      if (firstAttempt) {
        if (pending.length < 4) return;
        const length = pending.readInt32BE(0);
        if (length < 8 || length > 1048576) {
          allowServerError = new Error('PostgreSQL sslmode=allow peer received an invalid plaintext startup');
          socket.destroy();
          return;
        }
        if (pending.length < length) return;
        const startup = pending.subarray(0, length);
        if (startup.readInt32BE(4) !== 196608
            || !startup.includes(Buffer.from('user\0gotro\0'))
            || !startup.includes(Buffer.from('database\0gotro\0'))) {
          allowServerError = new Error('PostgreSQL sslmode=allow peer received unexpected plaintext startup parameters');
          socket.destroy();
          return;
        }
        allowCounts.plaintextStartup++;
        socket.write(message('E', Buffer.from('SERROR\0C28000\0MSSL required\0\0')));
        socket.end();
        return;
      }

      if (pending.length < 8) return;
      if (pending.length !== 8 || pending.readInt32BE(0) !== 8 || pending.readInt32BE(4) !== 80877103) {
        allowServerError = new Error('PostgreSQL sslmode=allow peer received an invalid SSLRequest');
        socket.destroy();
        return;
      }
      allowCounts.sslRequest++;
      socket.off('data', onPlainData);
      socket.write(Buffer.from('S'));

      const secured = new nodeTls.TLSSocket(socket, { isServer: true, secureContext: tls12Context });
      sockets.add(secured);
      secured.once('close', () => sockets.delete(secured));
      let startup = Buffer.alloc(0);
      let started = false;
      let handshakeCounted = false;
      secured.on('data', (secureChunk) => {
        if (!handshakeCounted) {
          handshakeCounted = true;
          allowCounts.handshake++;
        }
        if (!started) {
          startup = Buffer.concat([startup, secureChunk]);
          if (startup.length < 4) return;
          const length = startup.readInt32BE(0);
          if (length < 8 || length > 1048576) {
            allowServerError = new Error('PostgreSQL sslmode=allow peer received an invalid TLS startup');
            secured.destroy();
            return;
          }
          if (startup.length < length) return;
          const packet = startup.subarray(0, length);
          if (packet.readInt32BE(4) !== 196608
              || !packet.includes(Buffer.from('user\0gotro\0'))
              || !packet.includes(Buffer.from('database\0gotro\0'))) {
            allowServerError = new Error('PostgreSQL sslmode=allow peer received unexpected TLS startup parameters');
            secured.destroy();
            return;
          }
          started = true;
          allowCounts.startup++;
          secured.write(authAndReady);
          return;
        }
        if (secureChunk.length > 0 && secureChunk[0] !== 'X'.charCodeAt(0)) {
          allowServerError = new Error('PostgreSQL sslmode=allow peer received an unexpected frontend message');
          secured.destroy();
        }
      });
      secured.once('error', (error) => {
        if (error.code !== 'ECONNRESET' && error.code !== 'EPIPE') allowServerError ??= error;
      });
    };
    socket.on('data', onPlainData);
  });
  await new Promise((resolve, reject) => {
    allowServer.once('error', reject);
    allowServer.listen(0, '127.0.0.1', resolve);
  });
  const allowPort = allowServer.address().port;
  const file = 'D/Pg/PostgreSQL_integration.goose';
  console.log(`Goose integration run: ${file}`);
  let status = 1;
  try {
    const child = spawn(goose, ['run', file], {
      cwd: root,
      env: {
        ...process.env,
        GOTRO_PG_TEST_PORT: String(port),
        GOTRO_PG_TLS_TEST_PORT: String(tlsPort),
        GOTRO_PG_ALLOW_TEST_PORT: String(allowPort),
        GOTRO_PG_TLS_TEST_CA: certificate.certificatePath,
      },
      stdio: 'inherit',
    });
    status = await new Promise((resolve, reject) => {
      child.once('error', reject);
      child.once('close', (code) => resolve(code ?? 1));
    });
  } finally {
    for (const socket of sockets) socket.destroy();
    await new Promise((resolve) => server.close(resolve));
    await new Promise((resolve) => tlsServer.close(resolve));
    await new Promise((resolve) => allowServer.close(resolve));
    rmSync(certificate.directory, { recursive: true, force: true });
  }
  if (status !== 0
      || counts.startup !== 3
      || counts.sslRequest !== 2
      || counts.sslRefusal !== 2
      || counts.parse !== 235
      || counts.bind !== 350
      || counts.describe !== 350
      || counts.execute !== 350
      || counts.sync !== 350
      || tlsCounts.sslRequest !== 2
      || tlsCounts.handshake < 2
      || tlsCounts.startup !== 2
      || tlsCounts.tls12 !== 1
      || tlsCounts.tls13 !== 1
      || serverError !== null
      || allowCounts.connections !== 2
      || allowCounts.plaintextStartup !== 1
      || allowCounts.sslRequest !== 1
      || allowCounts.handshake < 1
      || allowCounts.startup !== 1
      || allowServerError !== null) {
    console.error(`PostgreSQL peer counts: ${JSON.stringify(counts)}`);
    if (serverError !== null) console.error(`PostgreSQL peer error: ${serverError.message}`);
    if (tlsCounts.sslRequest !== 2 || tlsCounts.handshake < 2 || tlsCounts.startup !== 2
        || tlsCounts.tls12 !== 1 || tlsCounts.tls13 !== 1) {
      console.error(`PostgreSQL TLS peer counts: ${JSON.stringify(tlsCounts)}`);
    }
    if (allowCounts.connections !== 2 || allowCounts.plaintextStartup !== 1
        || allowCounts.sslRequest !== 1 || allowCounts.handshake < 1 || allowCounts.startup !== 1) {
      console.error(`PostgreSQL sslmode=allow peer counts: ${JSON.stringify(allowCounts)}`);
    }
    if (allowServerError !== null) console.error(`PostgreSQL sslmode=allow peer error: ${allowServerError.message}`);
    process.exitCode = status || 1;
  }
}

async function runPostgresPoolIntegration() {
  const sockets = new Set();
  const counts = { sslRequest: 0, sslRefusal: 0, startup: 0, parse: 0, bind: 0, describe: 0, execute: 0, sync: 0, terminate: 0 };
  const tlsCounts = { sslRequest: 0, plainStartups: 0, handshake: 0, tls12: 0, tls13: 0, startup: 0, parse: 0, bind: 0, describe: 0, execute: 0, sync: 0, terminate: 0 };
  // The pool must connect to the resolved address while verifying TLS against
  // the original database hostname, not against that address.
  const tlsCertificate = testCertificate('postgres-pool', '127.0.0.2', ['LOCALHOST']);
  let tlsContext = nodeTls.createSecureContext({
    key: readFileSync(tlsCertificate.keyPath),
    cert: readFileSync(tlsCertificate.certificatePath),
    minVersion: 'TLSv1.2',
    maxVersion: 'TLSv1.2',
  });
  let serverError = null;
  let ignoreExpectedTlsFailure = false;
  let child = null;
  let childOutput = '';
  let closeChild = null;
  const message = (kind, body = Buffer.alloc(0)) => {
    const header = Buffer.alloc(5);
    header[0] = kind.charCodeAt(0);
    header.writeInt32BE(body.length + 4, 1);
    return Buffer.concat([header, body]);
  };
  const authAndReady = Buffer.concat([message('R', Buffer.alloc(4)), message('Z', Buffer.from('I'))]);
  const rowDescription = (() => {
    const name = Buffer.from('answer\0');
    const body = Buffer.alloc(2 + name.length + 18);
    let offset = 0;
    body.writeInt16BE(1, offset); offset += 2;
    name.copy(body, offset); offset += name.length;
    body.writeUInt32BE(0, offset); offset += 4;
    body.writeInt16BE(0, offset); offset += 2;
    body.writeUInt32BE(20, offset); offset += 4;
    body.writeInt16BE(8, offset); offset += 2;
    body.writeInt32BE(-1, offset); offset += 4;
    body.writeInt16BE(0, offset);
    return message('T', body);
  })();
  const dataRow = (() => {
    const value = Buffer.from('42');
    const body = Buffer.alloc(2 + 4 + value.length);
    body.writeInt16BE(1, 0);
    body.writeInt32BE(value.length, 2);
    value.copy(body, 6);
    return message('D', body);
  })();
  const commandComplete = message('C', Buffer.from('SELECT 1\0'));
  const parsedQuery = (body) => {
    const nameEnd = body.indexOf(0);
    const queryEnd = body.indexOf(0, nameEnd + 1);
    return nameEnd >= 0 && queryEnd > nameEnd
      ? body.subarray(nameEnd + 1, queryEnd).toString('utf8')
      : '';
  };
  const hasExpectedBind = (body) => {
    const portalEnd = body.indexOf(0);
    const statementEnd = body.indexOf(0, portalEnd + 1);
    if (portalEnd < 0 || statementEnd < 0) return false;
    let offset = statementEnd + 1;
    if (body.length < offset + 2) return false;
    const formatCount = body.readInt16BE(offset); offset += 2 + 2 * formatCount;
    if (body.length < offset + 2) return false;
    const parameterCount = body.readInt16BE(offset); offset += 2;
    if (parameterCount !== 1 || body.length < offset + 4) return false;
    const length = body.readInt32BE(offset); offset += 4;
    return length === 2 && body.length >= offset + length
      && body.subarray(offset, offset + length).toString('utf8') === '42';
  };
  const server = net.createServer((socket) => {
    sockets.add(socket);
    socket.once('close', () => sockets.delete(socket));
    let pending = Buffer.alloc(0);
    let started = false;
    let executed = 0;
    socket.on('data', (chunk) => {
      pending = Buffer.concat([pending, chunk]);
      if (!started) {
        while (pending.length >= 8) {
          const length = pending.readInt32BE(0);
          if (length < 8 || length > 1048576) {
            serverError ??= new Error('PostgreSQL pool peer received an invalid startup packet');
            socket.destroy();
            return;
          }
          if (pending.length < length) return;
          const code = pending.readInt32BE(4);
          if (code === 80877103) {
            counts.sslRequest++;
            counts.sslRefusal++;
            pending = pending.subarray(length);
            socket.write(Buffer.from('N'));
            continue;
          }
          pending = pending.subarray(length);
          started = true;
          counts.startup++;
          socket.write(authAndReady);
          break;
        }
      }
      const replies = [];
      while (started && pending.length >= 5) {
        const length = pending.readInt32BE(1);
        if (length < 4 || length > 1048576) {
          serverError ??= new Error('PostgreSQL pool peer received an invalid frontend message');
          socket.destroy();
          return;
        }
        if (pending.length < length + 1) break;
        const kind = String.fromCharCode(pending[0]);
        const body = pending.subarray(5, length + 1);
        pending = pending.subarray(length + 1);
        if (kind === 'P') {
          counts.parse++;
          if (parsedQuery(body) !== 'SELECT $1::bigint') {
            serverError ??= new Error('PostgreSQL pool peer received an unexpected prepared query');
            socket.destroy();
            return;
          }
          replies.push(message('1'));
        } else if (kind === 'B') {
          counts.bind++;
          if (!hasExpectedBind(body)) {
            serverError ??= new Error('PostgreSQL pool peer received an unexpected bind parameter');
            socket.destroy();
            return;
          }
          replies.push(message('2'));
        }
        else if (kind === 'D') { counts.describe++; replies.push(rowDescription); }
        else if (kind === 'E') {
          counts.execute++;
          executed++;
          replies.push(dataRow, commandComplete);
        } else if (kind === 'S') {
          counts.sync++;
          replies.push(message('Z', Buffer.from('I')));
          if (executed === 2) setTimeout(() => socket.destroy(), 25);
        } else if (kind === 'C') replies.push(message('3'));
        else if (kind === 'H') continue;
        else if (kind === 'X') {
          counts.terminate++;
          socket.end();
          return;
        } else {
          serverError ??= new Error(`PostgreSQL pool peer received unexpected frontend message ${kind}`);
          socket.destroy();
          return;
        }
      }
      if (replies.length > 0) socket.write(Buffer.concat(replies));
    });
  });
  const tlsServer = net.createServer((socket) => {
    sockets.add(socket);
    socket.once('close', () => sockets.delete(socket));
    let clearPending = Buffer.alloc(0);
    const startTls = () => {
      socket.write(Buffer.from('S'));
      const secured = new nodeTls.TLSSocket(socket, { isServer: true, secureContext: tlsContext });
      sockets.add(secured);
      secured.once('close', () => sockets.delete(secured));
      secured.on('error', (error) => {
        if (!ignoreExpectedTlsFailure && error.code !== 'ECONNRESET' && error.code !== 'EPIPE') serverError ??= error;
      });
      let pending = Buffer.alloc(0);
      let started = false;
      let executed = 0;
      let handshakeCounted = false;
      secured.on('data', (encryptedPlaintext) => {
        if (!handshakeCounted) {
          handshakeCounted = true;
          tlsCounts.handshake++;
          if (secured.getProtocol() === 'TLSv1.2') tlsCounts.tls12++;
          if (secured.getProtocol() === 'TLSv1.3') tlsCounts.tls13++;
        }
        pending = Buffer.concat([pending, encryptedPlaintext]);
        if (!started) {
          if (pending.length < 4) return;
          const length = pending.readInt32BE(0);
          if (length < 8 || length > 1048576) {
            serverError ??= new Error('PostgreSQL TLS pool peer received an invalid startup packet');
            secured.destroy();
            return;
          }
          if (pending.length < length) return;
          if (pending.readInt32BE(4) !== 196608
              || !pending.subarray(0, length).includes(Buffer.from('user\0gotro\0'))
              || !pending.subarray(0, length).includes(Buffer.from('database\0gotro\0'))) {
            serverError ??= new Error('PostgreSQL TLS pool peer received unexpected startup settings');
            secured.destroy();
            return;
          }
          pending = pending.subarray(length);
          started = true;
          tlsCounts.startup++;
          secured.write(authAndReady);
        }
        const replies = [];
        while (started && pending.length >= 5) {
          const length = pending.readInt32BE(1);
          if (length < 4 || length > 1048576) {
            serverError ??= new Error('PostgreSQL TLS pool peer received an invalid frontend message');
            secured.destroy();
            return;
          }
          if (pending.length < length + 1) break;
          const kind = String.fromCharCode(pending[0]);
          const body = pending.subarray(5, length + 1);
          pending = pending.subarray(length + 1);
          if (kind === 'P') {
            tlsCounts.parse++;
            if (parsedQuery(body) !== 'SELECT $1::bigint') {
              serverError ??= new Error('PostgreSQL TLS pool peer received an unexpected prepared query');
              secured.destroy();
              return;
            }
            replies.push(message('1'));
          } else if (kind === 'B') {
            tlsCounts.bind++;
            if (!hasExpectedBind(body)) {
              serverError ??= new Error('PostgreSQL TLS pool peer received an unexpected bind parameter');
              secured.destroy();
              return;
            }
            replies.push(message('2'));
          } else if (kind === 'D') {
            tlsCounts.describe++;
            replies.push(rowDescription);
          } else if (kind === 'E') {
            tlsCounts.execute++;
            executed++;
            replies.push(dataRow, commandComplete);
          } else if (kind === 'S') {
            tlsCounts.sync++;
            replies.push(message('Z', Buffer.from('I')));
          } else if (kind === 'C') {
            replies.push(message('3'));
          } else if (kind !== 'H') {
            if (kind === 'X') tlsCounts.terminate++;
            else serverError ??= new Error(`PostgreSQL TLS pool peer received unexpected frontend message ${kind}`);
            secured.end();
            return;
          }
        }
        if (replies.length > 0) secured.write(Buffer.concat(replies));
      });
    };
    const onClearData = (chunk) => {
      clearPending = Buffer.concat([clearPending, chunk]);
      if (clearPending.length < 8) return;
      if (clearPending.readInt32BE(0) === 8 && clearPending.readInt32BE(4) === 80877103) {
        tlsCounts.sslRequest++;
        socket.off('data', onClearData);
        startTls();
        return;
      }
      const packetLength = clearPending.readInt32BE(0);
      if (packetLength < 8 || packetLength > 1048576) {
        serverError ??= new Error('PostgreSQL TLS pool peer received an invalid SSLRequest');
        socket.destroy();
        return;
      }
      if (clearPending.length < packetLength) return;
      if (clearPending.readInt32BE(4) !== 196608) {
        serverError ??= new Error('PostgreSQL TLS pool peer received an unexpected plaintext packet');
        socket.destroy();
        return;
      }
      tlsCounts.plainStartups++;
      socket.off('data', onClearData);
      const errorFields = Buffer.concat([
        Buffer.from('SFATAL\0', 'binary'),
        Buffer.from('VFATAL\0', 'binary'),
        Buffer.from('C28000\0', 'binary'),
        Buffer.from('MSSL is required\0', 'binary'),
        Buffer.from([0]),
      ]);
      socket.end(message('E', errorFields));
    };
    socket.on('data', onClearData);
  });
  const probe = net.createServer();
  let directory = null;
  let hostnameMismatchCertificate = null;
  try {
    await new Promise((resolve, reject) => {
      server.once('error', reject);
      server.listen(0, '127.0.0.1', resolve);
    });
    const dbPort = server.address().port;
    await new Promise((resolve, reject) => {
      tlsServer.once('error', reject);
      tlsServer.listen(0, '127.0.0.1', resolve);
    });
    const tlsDbPort = tlsServer.address().port;
    await new Promise((resolve, reject) => {
      probe.once('error', reject);
      probe.listen(0, '127.0.0.1', resolve);
    });
    const httpPort = probe.address().port;
    const usedHttpPorts = new Set([httpPort]);
    await new Promise((resolve, reject) => probe.close((error) => error ? reject(error) : resolve()));

    const { executable, directory: buildDirectory } = buildGooseProgram(
      'D/Pg/PostgreSQL_pool_server.integration.goose', 'gotro-pg-pool-');
    directory = buildDirectory;
    console.log('Goose integration run: D/Pg/PostgreSQL_pool_server.integration.goose');
    child = spawn(executable, [], {
      cwd: root,
      env: {
        ...process.env,
        GOTRO_PG_POOL_URL: `postgres://gotro@LOCALHOST:${dbPort}/gotro?sslmode=disable`,
        GOTRO_PG_POOL_SSLMODE: 'prefer',
        GOTRO_PG_POOL_HTTP_PORT: String(httpPort),
      },
      stdio: ['ignore', 'pipe', 'pipe'],
    });
    child.stdout.setEncoding('utf8');
    child.stderr.setEncoding('utf8');
    child.stdout.on('data', (chunk) => { childOutput = (childOutput + chunk).slice(-2048); });
    child.stderr.on('data', (chunk) => { childOutput = (childOutput + chunk).slice(-2048); });
    closeChild = new Promise((resolve) => child.once('close', (code, signal) => resolve({ code, signal })));

    const requestPath = (targetPort, pathname) => new Promise((resolve, reject) => {
      const request = httpServer.get({ hostname: '127.0.0.1', port: targetPort, path: pathname, timeout: 2000 }, (response) => {
        const chunks = [];
        response.on('data', (chunk) => chunks.push(chunk));
        response.once('end', () => resolve({
          status: response.statusCode,
          body: Buffer.concat(chunks).toString('utf8'),
        }));
      });
      request.once('timeout', () => request.destroy(new Error('PostgreSQL pool HTTP request timed out')));
      request.once('error', reject);
      request.end();
    });
    const failureCheck = async (targetDbPort, caPath, expectedText, sslMode = 'require', host = '127.0.0.1') => {
      for (let attempt = 0; attempt < 10; attempt++) {
        let httpPortForCheck = 0;
        for (let allocation = 0; allocation < 10; allocation++) {
          await new Promise((resolve, reject) => {
            probe.once('error', reject);
            probe.listen(0, '127.0.0.1', resolve);
          });
          const candidate = probe.address().port;
          await new Promise((resolve, reject) => probe.close((error) => error ? reject(error) : resolve()));
          if (!usedHttpPorts.has(candidate)) {
            httpPortForCheck = candidate;
            usedHttpPorts.add(candidate);
            break;
          }
        }
        if (httpPortForCheck === 0) throw new Error('Could not allocate a fresh PostgreSQL pool HTTP test port');
        childOutput = '';
        child = spawn(executable, [], {
          cwd: root,
          env: {
            ...process.env,
            GOTRO_PG_POOL_URL: `postgres://gotro@${host}:${targetDbPort}/gotro?sslmode=disable`,
            GOTRO_PG_POOL_SSLMODE: sslMode,
            GOTRO_PG_POOL_CA: caPath,
            GOTRO_PG_POOL_HTTP_PORT: String(httpPortForCheck),
          },
          stdio: ['ignore', 'pipe', 'pipe'],
        });
        child.stdout.setEncoding('utf8');
        child.stderr.setEncoding('utf8');
        child.stdout.on('data', (chunk) => { childOutput = (childOutput + chunk).slice(-2048); });
        child.stderr.on('data', (chunk) => { childOutput = (childOutput + chunk).slice(-2048); });
        closeChild = new Promise((resolve) => child.once('close', (code, signal) => resolve({ code, signal })));
        const readyBy = Date.now() + 10000;
        let ready = null;
        let exitedBeforeReady = false;
        while (Date.now() < readyBy) {
          if (child.exitCode !== null || child.signalCode !== null) {
            exitedBeforeReady = true;
            break;
          }
          try {
            ready = await requestPath(httpPortForCheck, '/health');
            break;
          } catch {
            await new Promise((resolve) => setTimeout(resolve, 50));
          }
        }
        if (exitedBeforeReady) {
          await closeChild;
          if (/address already in use/i.test(childOutput)) continue;
          throw new Error(`PostgreSQL TLS failure-check server exited before accepting requests on port ${httpPortForCheck}: ${childOutput}`);
        }
        if (ready === null || ready.status !== 200 || ready.body !== 'ready') {
          throw new Error(`PostgreSQL TLS failure-check server did not become ready on port ${httpPortForCheck}: ${JSON.stringify(ready)}; ${childOutput}`);
        }
        const response = await requestPath(httpPortForCheck, '/db');
        if (response.status !== 503 || !response.body.includes(expectedText)) {
          throw new Error(`PostgreSQL TLS failure path returned an unexpected response: ${JSON.stringify(response)}; ${childOutput}`);
        }
        child.kill('SIGTERM');
        const result = await Promise.race([
          closeChild,
          new Promise((resolve) => setTimeout(() => resolve(null), 5000)),
        ]);
        if (result === null) {
          child.kill('SIGKILL');
          throw new Error(`PostgreSQL TLS failure-check server did not stop cleanly: ${childOutput}`);
        }
        if (result.code !== 0) throw new Error(`PostgreSQL TLS failure-check server exited ${result.code}: ${childOutput}`);
        return;
      }
      throw new Error('PostgreSQL TLS failure-check server could not acquire a free HTTP port after 10 attempts');
    };
    const deadline = Date.now() + 10000;
    let health = null;
    let lastError = null;
    while (Date.now() < deadline) {
      if (child.exitCode !== null || child.signalCode !== null) {
        throw new Error(`PostgreSQL pool HTTP server exited before accepting requests: ${childOutput}`);
      }
      try {
        health = await requestPath(httpPort, '/health');
        break;
      } catch (error) {
        lastError = error;
        await new Promise((resolve) => setTimeout(resolve, 50));
      }
    }
    if (health === null || health.status !== 200 || health.body !== 'ready') {
      throw new Error(`PostgreSQL pool HTTP server did not become ready: ${lastError}; ${JSON.stringify(health)}; ${childOutput}`);
    }

    const concurrent = await Promise.all([requestPath(httpPort, '/db'), requestPath(httpPort, '/db')]);
    if (concurrent.some((response) => response.status !== 200 || response.body !== '42')) {
      throw new Error(`PostgreSQL pool did not answer concurrent queries: ${JSON.stringify(concurrent)}; ${childOutput}`);
    }
    await new Promise((resolve) => setTimeout(resolve, 60));
    const reconnected = await requestPath(httpPort, '/db');
    if (reconnected.status !== 200 || reconnected.body !== '42') {
      throw new Error(`PostgreSQL pool did not reconnect after the peer closed an idle connection: ${JSON.stringify(reconnected)}; ${childOutput}`);
    }

    child.kill('SIGTERM');
    const result = await Promise.race([
      closeChild,
      new Promise((resolve) => setTimeout(() => resolve(null), 5000)),
    ]);
    if (result === null) {
      child.kill('SIGKILL');
      throw new Error(`PostgreSQL pool HTTP server did not stop cleanly: ${childOutput}`);
    }
    if (result.code !== 0 || counts.sslRequest !== 2 || counts.sslRefusal !== 2 || counts.startup !== 2
        || counts.execute !== 3 || counts.sync !== 3 || counts.terminate < 1 || serverError !== null) {
      throw new Error(`PostgreSQL pool lifecycle/reconnect checks failed: result=${JSON.stringify(result)}, counts=${JSON.stringify(counts)}, peerError=${serverError?.message ?? 'none'}, output=${childOutput}`);
    }
    await new Promise((resolve, reject) => {
      probe.once('error', reject);
      probe.listen(0, '127.0.0.1', resolve);
    });
    const tlsHttpPort = probe.address().port;
    usedHttpPorts.add(tlsHttpPort);
    await new Promise((resolve, reject) => probe.close((error) => error ? reject(error) : resolve()));
    childOutput = '';
    child = spawn(executable, [], {
      cwd: root,
      env: {
        ...process.env,
        GOTRO_PG_POOL_URL: `postgres://gotro@LOCALHOST:${tlsDbPort}/gotro?sslmode=disable`,
        GOTRO_PG_POOL_SSLMODE: 'require',
        GOTRO_PG_POOL_CA: tlsCertificate.certificatePath,
        GOTRO_PG_POOL_HTTP_PORT: String(tlsHttpPort),
      },
      stdio: ['ignore', 'pipe', 'pipe'],
    });
    child.stdout.setEncoding('utf8');
    child.stderr.setEncoding('utf8');
    child.stdout.on('data', (chunk) => { childOutput = (childOutput + chunk).slice(-2048); });
    child.stderr.on('data', (chunk) => { childOutput = (childOutput + chunk).slice(-2048); });
    closeChild = new Promise((resolve) => child.once('close', (code, signal) => resolve({ code, signal })));
    const tlsDeadline = Date.now() + 10000;
    let tlsHealth = null;
    lastError = null;
    while (Date.now() < tlsDeadline) {
      if (child.exitCode !== null || child.signalCode !== null) {
        throw new Error(`PostgreSQL TLS pool HTTP server exited before accepting requests: ${childOutput}`);
      }
      try {
        tlsHealth = await requestPath(tlsHttpPort, '/health');
        break;
      } catch (error) {
        lastError = error;
        await new Promise((resolve) => setTimeout(resolve, 50));
      }
    }
    if (tlsHealth === null || tlsHealth.status !== 200 || tlsHealth.body !== 'ready') {
      throw new Error(`PostgreSQL TLS pool HTTP server did not become ready: ${lastError}; ${JSON.stringify(tlsHealth)}; ${childOutput}`);
    }
    const tlsResponse = await requestPath(tlsHttpPort, '/db');
    if (tlsResponse.status !== 200 || tlsResponse.body !== '42') {
      throw new Error(`PostgreSQL pool TLS query failed: ${JSON.stringify(tlsResponse)}; ${childOutput}`);
    }
    child.kill('SIGTERM');
    const tlsResult = await Promise.race([
      closeChild,
      new Promise((resolve) => setTimeout(() => resolve(null), 5000)),
    ]);
    if (tlsResult === null) {
      child.kill('SIGKILL');
      throw new Error(`PostgreSQL TLS pool HTTP server did not stop cleanly: ${childOutput}`);
    }
    if (tlsResult.code !== 0 || tlsCounts.sslRequest !== 1 || tlsCounts.handshake < 1
        || tlsCounts.tls12 !== 1 || tlsCounts.tls13 !== 0
        || tlsCounts.startup !== 1 || tlsCounts.execute !== 1 || tlsCounts.sync !== 1
        || tlsCounts.terminate < 1 || serverError !== null) {
      throw new Error(`PostgreSQL pool TLS checks failed: result=${JSON.stringify(tlsResult)}, counts=${JSON.stringify(tlsCounts)}, peerError=${serverError?.message ?? 'none'}, output=${childOutput}`);
    }
    tlsContext = nodeTls.createSecureContext({
      key: readFileSync(tlsCertificate.keyPath),
      cert: readFileSync(tlsCertificate.certificatePath),
      minVersion: 'TLSv1.3',
      maxVersion: 'TLSv1.3',
    });
    await new Promise((resolve, reject) => {
      probe.once('error', reject);
      probe.listen(0, '127.0.0.1', resolve);
    });
    const allowHttpPort = probe.address().port;
    usedHttpPorts.add(allowHttpPort);
    await new Promise((resolve, reject) => probe.close((error) => error ? reject(error) : resolve()));
    childOutput = '';
    child = spawn(executable, [], {
      cwd: root,
      env: {
        ...process.env,
        GOTRO_PG_POOL_URL: `postgres://gotro@LOCALHOST:${tlsDbPort}/gotro?sslmode=disable`,
        GOTRO_PG_POOL_SSLMODE: 'allow',
        GOTRO_PG_POOL_CA: tlsCertificate.certificatePath,
        GOTRO_PG_POOL_HTTP_PORT: String(allowHttpPort),
      },
      stdio: ['ignore', 'pipe', 'pipe'],
    });
    child.stdout.setEncoding('utf8');
    child.stderr.setEncoding('utf8');
    child.stdout.on('data', (chunk) => { childOutput = (childOutput + chunk).slice(-2048); });
    child.stderr.on('data', (chunk) => { childOutput = (childOutput + chunk).slice(-2048); });
    closeChild = new Promise((resolve) => child.once('close', (code, signal) => resolve({ code, signal })));
    const allowDeadline = Date.now() + 10000;
    let allowHealth = null;
    lastError = null;
    while (Date.now() < allowDeadline) {
      if (child.exitCode !== null || child.signalCode !== null) {
        throw new Error(`PostgreSQL allow-mode HTTP server exited before accepting requests: ${childOutput}`);
      }
      try {
        allowHealth = await requestPath(allowHttpPort, '/health');
        break;
      } catch (error) {
        lastError = error;
        await new Promise((resolve) => setTimeout(resolve, 50));
      }
    }
    if (allowHealth === null || allowHealth.status !== 200 || allowHealth.body !== 'ready') {
      throw new Error(`PostgreSQL allow-mode HTTP server did not become ready: ${lastError}; ${JSON.stringify(allowHealth)}; ${childOutput}`);
    }
    const allowResponse = await requestPath(allowHttpPort, '/db');
    if (allowResponse.status !== 200 || allowResponse.body !== '42') {
      throw new Error(`PostgreSQL pool allow-mode TLS retry failed: ${JSON.stringify(allowResponse)}; ${childOutput}`);
    }
    child.kill('SIGTERM');
    const allowResult = await Promise.race([
      closeChild,
      new Promise((resolve) => setTimeout(() => resolve(null), 5000)),
    ]);
    if (allowResult === null) {
      child.kill('SIGKILL');
      throw new Error(`PostgreSQL allow-mode HTTP server did not stop cleanly: ${childOutput}`);
    }
    if (allowResult.code !== 0 || tlsCounts.plainStartups !== 1 || tlsCounts.sslRequest !== 2
        || tlsCounts.tls12 !== 1 || tlsCounts.tls13 !== 1
        || tlsCounts.handshake < 2 || tlsCounts.startup !== 2 || tlsCounts.execute !== 2
        || tlsCounts.sync !== 2 || tlsCounts.terminate < 2 || serverError !== null) {
      throw new Error(`PostgreSQL allow-mode plaintext/TLS checks failed: result=${JSON.stringify(allowResult)}, counts=${JSON.stringify(tlsCounts)}, peerError=${serverError?.message ?? 'none'}, output=${childOutput}`);
    }
    await failureCheck(dbPort, '', 'PostgreSQL server refused TLS');
    hostnameMismatchCertificate = testCertificate('postgres-pool-wrong-host', '127.0.0.2');
    tlsContext = nodeTls.createSecureContext({
      key: readFileSync(hostnameMismatchCertificate.keyPath),
      cert: readFileSync(hostnameMismatchCertificate.certificatePath),
      minVersion: 'TLSv1.3',
      maxVersion: 'TLSv1.3',
    });
    ignoreExpectedTlsFailure = true;
    await failureCheck(tlsDbPort, hostnameMismatchCertificate.certificatePath, 'PostgreSQL TLS handshake failed', 'allow', 'LOCALHOST');
    if (counts.sslRequest !== 3 || counts.sslRefusal !== 3 || tlsCounts.sslRequest !== 3
        || tlsCounts.plainStartups !== 2 || tlsCounts.startup !== 2 || tlsCounts.execute !== 2) {
      throw new Error(`PostgreSQL pool SSL refusal and hostname-verification counts differed: plain=${JSON.stringify(counts)}, tls=${JSON.stringify(tlsCounts)}`);
    }
    console.log('Gotro Goose PostgreSQL pool queue, TLS fallback, verified TLS, allow-mode retry, reuse, and shutdown checks: ok');
  } finally {
    if (child && child.exitCode === null && child.signalCode === null) {
      child.kill('SIGTERM');
      const result = await Promise.race([
        closeChild,
        new Promise((resolve) => setTimeout(() => resolve(null), 3000)),
      ]);
      if (result === null) child.kill('SIGKILL');
    }
    for (const socket of sockets) socket.destroy();
    await new Promise((resolve) => server.close(resolve));
    await new Promise((resolve) => tlsServer.close(resolve));
    if (directory !== null) rmSync(directory, { recursive: true, force: true });
    rmSync(tlsCertificate.directory, { recursive: true, force: true });
    if (hostnameMismatchCertificate !== null) rmSync(hostnameMismatchCertificate.directory, { recursive: true, force: true });
  }
}

async function runElasticsearchIntegration() {
  const expectedQuery = '{"query":{"match":{"title":"goose"}}}';
  const expectedAnyQuery = '{"query":{"match":{"title":"goose"}},"size":10}';
  const pingResponse = '{"name":"node","cluster_name":"gotro","version":{"number":"8.0.0"},"tagline":"You Know, for Search"}';
  const searchResponse = JSON.stringify({
    took: 3,
    hits: {
      total: { value: 2, relation: 'eq' },
      hits: [
        { _id: '1', _source: { title: 'Goose', active: true, nested: { score: 2.5 }, tags: ['jazz', 'search'] } },
        { _id: '2', _source: { quote: 'a\nb', unicode: '世界' } },
      ],
    },
  });
  const expected = [
    { method: 'GET', url: '/', body: '', response: pingResponse },
    { method: 'GET', url: '/invalid/', body: '', response: 'not-json' },
    { method: 'GET', url: '/status/', body: '', status: 503, response: pingResponse },
    { method: 'POST', url: '/catalog/_search', body: expectedAnyQuery, response: searchResponse },
    { method: 'POST', url: '/catalog/_search', body: expectedQuery, response: searchResponse },
  ];
  let requestCount = 0;
  let serverError = null;
  const server = httpServer.createServer((request, response) => {
    const chunks = [];
    request.on('data', (chunk) => chunks.push(chunk));
    request.on('end', () => {
      const actualBody = Buffer.concat(chunks).toString('utf8');
      const expectedRequest = expected[requestCount];
      const contentType = request.headers['content-type'] ?? '';
      if (expectedRequest === undefined
          || request.method !== expectedRequest.method
          || request.url !== expectedRequest.url
          || actualBody !== expectedRequest.body
          || (actualBody.length > 0 && !contentType.startsWith('application/json'))
          || request.headers.authorization !== undefined) {
        serverError = new Error(`Unexpected Elasticsearch request ${requestCount + 1}: ${request.method} ${request.url}`);
        response.writeHead(500, { 'Content-Type': 'application/json' });
        response.end('{"error":"unexpected request"}');
        return;
      }
      requestCount++;
      response.writeHead(expectedRequest.status ?? 200, { 'Content-Type': 'application/json' });
      response.end(expectedRequest.response);
    });
  });
  await new Promise((resolve, reject) => {
    server.once('error', reject);
    server.listen(0, '127.0.0.1', resolve);
  });
  const port = server.address().port;
  const file = 'D/Es/Elasticsearch_integration.goose';
  console.log(`Goose integration run: ${file}`);
  let status = 1;
  try {
    const child = spawn(goose, ['run', file], {
      cwd: root,
      env: { ...process.env, GOTRO_ES_TEST_PORT: String(port) },
      stdio: 'inherit',
    });
    status = await new Promise((resolve, reject) => {
      child.once('error', reject);
      child.once('close', (code) => resolve(code ?? 1));
    });
  } finally {
    await new Promise((resolve) => server.close(resolve));
  }
  if (status !== 0 || requestCount !== expected.length || serverError !== null) {
    if (requestCount !== expected.length) console.error(`Expected ${expected.length} Elasticsearch requests, got ${requestCount}`);
    if (serverError !== null) console.error(`Unexpected Elasticsearch peer request: ${serverError.message}`);
    process.exitCode = status || 1;
  }
}

function runGooseCryptoInteroperability() {
  const file = 'S/Crypto_interop.integration.goose';
  console.log(`Goose interoperability run: ${file}`);
  const gooseResult = spawnSync(goose, ['run', file], {
    cwd: root,
    env: process.env,
    encoding: 'utf8',
  });
  if (gooseResult.error) throw gooseResult.error;
  if (gooseResult.status !== 0) {
    if (gooseResult.stdout) process.stdout.write(gooseResult.stdout);
    if (gooseResult.stderr) process.stderr.write(gooseResult.stderr);
    process.exitCode = gooseResult.status ?? 1;
    return;
  }
  const aesMatches = [...(gooseResult.stdout ?? '').matchAll(/^GOTRO_AES_CIPHERTEXT=([A-Za-z0-9]+)$/gm)];
  const aesGCMMatches = [...(gooseResult.stdout ?? '').matchAll(/^GOTRO_AES_GCM_CIPHERTEXT=(gcm1:[A-Za-z0-9]+)$/gm)];
  const aesGCMNestedMatches = [...(gooseResult.stdout ?? '').matchAll(/^GOTRO_AES_GCM_NESTED_CIPHERTEXT=(gcm1:[A-Za-z0-9]+)$/gm)];
  const bcryptMatches = [...(gooseResult.stdout ?? '').matchAll(/^GOTRO_BCRYPT_HASH=(\$2a\$[0-9]{2}\$[./A-Za-z0-9]{53})$/gm)];
  if (aesMatches.length !== 1 || aesGCMMatches.length !== 1 || aesGCMNestedMatches.length !== 1 || bcryptMatches.length !== 1) {
    console.error(`Expected Goose AES, scalar and nested AES-GCM envelopes, and a bcrypt hash marker from ${file}`);
    process.exitCode = 1;
    return;
  }
  const aesResult = spawnSync('go', ['test', './S', '-run', '^TestGooseAESInteroperability$', '-count=1'], {
    cwd: root,
    env: { ...process.env, GOTRO_GOOSE_AES_CIPHERTEXT: aesMatches[0][1] },
    encoding: 'utf8',
  });
  if (aesResult.error) throw aesResult.error;
  if (aesResult.stdout) process.stdout.write(aesResult.stdout);
  if (aesResult.stderr) process.stderr.write(aesResult.stderr);
  if (aesResult.status !== 0) {
    process.exitCode = aesResult.status ?? 1;
    return;
  }
  const aesGCMResult = spawnSync('go', ['test', './S', '-run', '^TestGooseAESGCMInteroperability$', '-count=1'], {
    cwd: root,
    env: { ...process.env, GOTRO_GOOSE_AES_GCM_CIPHERTEXT: aesGCMMatches[0][1] },
    encoding: 'utf8',
  });
  if (aesGCMResult.error) throw aesGCMResult.error;
  if (aesGCMResult.stdout) process.stdout.write(aesGCMResult.stdout);
  if (aesGCMResult.stderr) process.stderr.write(aesGCMResult.stderr);
  if (aesGCMResult.status !== 0) {
    process.exitCode = aesGCMResult.status ?? 1;
    return;
  }
  const aesGCMNestedResult = spawnSync('go', ['test', './S', '-run', '^TestGooseAESGCMNestedInteroperability$', '-count=1'], {
    cwd: root,
    env: { ...process.env, GOTRO_GOOSE_AES_GCM_NESTED_CIPHERTEXT: aesGCMNestedMatches[0][1] },
    encoding: 'utf8',
  });
  if (aesGCMNestedResult.error) throw aesGCMNestedResult.error;
  if (aesGCMNestedResult.stdout) process.stdout.write(aesGCMNestedResult.stdout);
  if (aesGCMNestedResult.stderr) process.stderr.write(aesGCMNestedResult.stderr);
  if (aesGCMNestedResult.status !== 0) {
    process.exitCode = aesGCMNestedResult.status ?? 1;
    return;
  }
  const bcryptResult = spawnSync('go', ['test', './S', '-run', '^TestGooseBcryptInteroperability$', '-count=1'], {
    cwd: root,
    env: { ...process.env, GOTRO_GOOSE_BCRYPT_HASH: bcryptMatches[0][1] },
    encoding: 'utf8',
  });
  if (bcryptResult.error) throw bcryptResult.error;
  if (bcryptResult.stdout) process.stdout.write(bcryptResult.stdout);
  if (bcryptResult.stderr) process.stderr.write(bcryptResult.stderr);
  if (bcryptResult.status !== 0) process.exitCode = bcryptResult.status ?? 1;
}

async function runW2MailIntegration() {
  const trustedCertificate = testCertificate('w2-mail', '127.0.0.1', ['localhost']);
  const mismatchedCertificate = testCertificate('w2-mail-mismatch', '127.0.0.1', ['wrong.local']);
  const fixtureDirectory = mkdtempSync(path.join(os.tmpdir(), 'gotro-w2-mail-fixture-'));
  const attachmentPath = path.join(fixtureDirectory, 'note.txt');
  const missingAttachmentPath = path.join(fixtureDirectory, 'missing.txt');
  writeFileSync(attachmentPath, 'attachment-data');
  const audioPath = path.join(fixtureDirectory, 'clip.MP3');
  const jsonPath = path.join(fixtureDirectory, 'data.JSON');
  const zipPath = path.join(fixtureDirectory, 'archive.ZIP');
  writeFileSync(audioPath, 'audio-data');
  writeFileSync(jsonPath, '{"fixture":true}');
  writeFileSync(zipPath, 'zip-data');
  const peers = [];

  function createPeer(certificate, authMechanism = 'PLAIN') {
    const commands = [];
    const recipients = [];
    const messages = [];
    const errors = [];
    const sockets = new Set();
    const tlsContext = nodeTls.createSecureContext({
      key: readFileSync(certificate.keyPath),
      cert: readFileSync(certificate.certificatePath),
      minVersion: 'TLSv1.3',
      maxVersion: 'TLSv1.3',
    });
    const server = net.createServer((socket) => {
      sockets.add(socket);
      socket.once('close', () => sockets.delete(socket));
      socket.on('error', (error) => {
        if (error.code !== 'ECONNRESET' && error.code !== 'EPIPE') errors.push(error.message);
      });
      let active = socket;
      let pending = Buffer.alloc(0);
      let state = 'command';
      let message = [];
      const cramChallenge = '<1896.697170952@postoffice.reston.mci.net>';
      const write = (text) => active.write(text);
      const onData = (chunk) => {
        pending = Buffer.concat([pending, chunk]);
        while (true) {
          const end = pending.indexOf('\r\n');
          if (end < 0) return;
          const line = pending.subarray(0, end).toString('utf8');
          pending = pending.subarray(end + 2);
          if (state === 'cram-response') {
            const response = Buffer.from(line, 'base64').toString('utf8');
            const digest = createHmac('md5', 'fixture-password').update(cramChallenge).digest('hex');
            const expected = `sender@example.test ${digest}`;
            if (response !== expected) {
              errors.push(`client CRAM-MD5 response mismatch: ${response}`);
              write('535 5.7.8 invalid CRAM-MD5 response\r\n');
            } else {
              write('235 2.7.0 authenticated\r\n');
            }
            state = 'command';
            continue;
          }
          if (state === 'data') {
            if (line === '.') {
              messages.push(message.join('\r\n') + '\r\n');
              message = [];
              state = 'command';
              write('250 2.0.0 queued\r\n');
            } else {
              message.push(line.startsWith('..') ? line.slice(1) : line);
            }
            continue;
          }
          commands.push(line);
          if (line.startsWith('EHLO ')) {
            write(active === socket
              ? `250-localhost\r\n250-STARTTLS\r\n250 AUTH ${authMechanism}\r\n`
              : `250-localhost\r\n250 AUTH ${authMechanism}\r\n`);
          } else if (line === 'STARTTLS') {
            if (active !== socket) {
              errors.push('client requested STARTTLS more than once');
              active.destroy();
              return;
            }
            write('220 2.0.0 begin TLS\r\n');
            socket.pause();
            socket.off('data', onData);
            const secured = new nodeTls.TLSSocket(socket, { isServer: true, secureContext: tlsContext });
            sockets.add(secured);
            secured.once('close', () => sockets.delete(secured));
            secured.on('error', (error) => {
              if (error.code !== 'ECONNRESET' && error.code !== 'EPIPE') errors.push(error.message);
            });
            active = secured;
            pending = Buffer.alloc(0);
            secured.on('data', onData);
            secured.resume();
            return;
          } else if (line.startsWith('AUTH PLAIN ')) {
            const decoded = Buffer.from(line.slice('AUTH PLAIN '.length), 'base64').toString('utf8');
            if (decoded !== '\0sender@example.test\0fixture-password') {
              errors.push('client sent unexpected AUTH PLAIN credentials');
              write('535 5.7.8 invalid credentials\r\n');
            } else {
              write('235 2.7.0 authenticated\r\n');
            }
          } else if (line === 'AUTH CRAM-MD5' && authMechanism === 'CRAM-MD5') {
            state = 'cram-response';
            write(`334 ${Buffer.from(cramChallenge).toString('base64')}\r\n`);
          } else if (line.startsWith('MAIL FROM:<')) {
            if (line !== 'MAIL FROM:<sender@example.test>') errors.push(`unexpected envelope sender ${line}`);
            write('250 2.1.0 sender accepted\r\n');
          } else if (line.startsWith('RCPT TO:<')) {
            recipients.push(line.slice('RCPT TO:<'.length, -1));
            write('250 2.1.5 recipient accepted\r\n');
          } else if (line === 'DATA') {
            state = 'data';
            write('354 end with dot\r\n');
          } else if (line === 'QUIT') {
            write('221 2.0.0 bye\r\n');
            active.end();
          } else {
            errors.push(`unexpected SMTP command ${line}`);
            write('500 5.5.1 unexpected command\r\n');
          }
        }
      };
      socket.write('220 localhost ESMTP fixture\r\n');
      socket.on('data', onData);
    });
    peers.push({ server, sockets, commands, recipients, messages, errors });
    return peers[peers.length - 1];
  }

  const trustedPeer = createPeer(trustedCertificate);
  const cramPeer = createPeer(trustedCertificate, 'CRAM-MD5');
  const mismatchPeer = createPeer(mismatchedCertificate);
  let compiledProgram = null;
  let child = null;
  let childOutput = '';
  try {
    await Promise.all(peers.map((peer) => new Promise((resolve, reject) => {
      peer.server.once('error', reject);
      peer.server.listen(0, '127.0.0.1', resolve);
    })));

    compiledProgram = buildGooseProgram('W2/mail/Mail_integration.goose', 'gotro-w2-mail-');
    child = spawn(compiledProgram.executable, [], {
      cwd: root,
      env: {
        ...process.env,
        GOTRO_W2_MAIL_PORT: String(trustedPeer.server.address().port),
        GOTRO_W2_MAIL_CRAM_PORT: String(cramPeer.server.address().port),
        GOTRO_W2_MAIL_MISMATCH_PORT: String(mismatchPeer.server.address().port),
        GOTRO_W2_MAIL_CA_PATH: trustedCertificate.certificatePath,
        GOTRO_W2_MAIL_MISMATCH_CA_PATH: mismatchedCertificate.certificatePath,
        GOTRO_W2_MAIL_ATTACHMENT_PATH: attachmentPath,
        GOTRO_W2_MAIL_AUDIO_PATH: audioPath,
        GOTRO_W2_MAIL_JSON_PATH: jsonPath,
        GOTRO_W2_MAIL_ZIP_PATH: zipPath,
        GOTRO_W2_MAIL_MISSING_ATTACHMENT_PATH: missingAttachmentPath,
      },
      stdio: ['ignore', 'pipe', 'pipe'],
    });
    child.stdout.setEncoding('utf8');
    child.stderr.setEncoding('utf8');
    child.stdout.on('data', (chunk) => { childOutput = (childOutput + chunk).slice(-4096); });
    child.stderr.on('data', (chunk) => { childOutput = (childOutput + chunk).slice(-4096); });
    const result = await new Promise((resolve, reject) => {
      const timeout = setTimeout(() => child.kill('SIGKILL'), 30000);
      child.once('error', reject);
      child.once('close', (code, signal) => {
        clearTimeout(timeout);
        resolve({ code, signal });
      });
    });
    if (result.code !== 0 || result.signal !== null) {
      throw new Error(`Goose SMTP integration failed (${result.code ?? result.signal}): ${childOutput}`);
    }
    if (trustedPeer.errors.length > 0) throw new Error(`SMTP fixture errors: ${trustedPeer.errors.join('; ')}`);
    if (cramPeer.errors.length > 0) throw new Error(`SMTP CRAM-MD5 fixture errors: ${cramPeer.errors.join('; ')}`);
    if (cramPeer.messages.length !== 1 || cramPeer.recipients.join(',') !== 'recipient@example.test'
      || !cramPeer.commands.includes('AUTH CRAM-MD5') || cramPeer.commands.some((command) => command.startsWith('AUTH PLAIN '))
      || !cramPeer.messages[0].includes('Subject: CRAM-MD5 integration\r\n')
      || !cramPeer.messages[0].includes(Buffer.from('<p>CRAM-MD5 body</p>').toString('base64'))) {
      throw new Error(`Goose SendRaw CRAM-MD5 fixture mismatch: commands=${cramPeer.commands.join('|')}, recipients=${cramPeer.recipients.join('|')}, messages=${cramPeer.messages.length}`);
    }
    if (trustedPeer.messages.length !== 6) throw new Error(`SMTP fixture received ${trustedPeer.messages.length} messages`);
    if (trustedPeer.recipients.join(',') !== 'sender@example.test,hidden@example.test,raw-recipient@example.test,sender@example.test,hidden@example.test,sender@example.test,hidden@example.test,sender@example.test,hidden@example.test,sender@example.test,hidden@example.test') {
      throw new Error(`SMTP envelope recipients = ${trustedPeer.recipients.join(',')}`);
    }
    const message = trustedPeer.messages[0];
    const mimeRoot = parseMIMEEntity(message);
    const mimeType = (entity) => (entity.headers.get('content-type') ?? '').split(';', 1)[0].trim().toLowerCase();
    if (mimeType(mimeRoot) !== 'multipart/mixed' || mimeRoot.children.length !== 2) {
      throw new Error(`SMTP MIME root should be multipart/mixed with alternative body and one ordinary attachment; got ${mimeType(mimeRoot)} with ${mimeRoot.children.length} parts`);
    }
    const mimeAlternative = mimeRoot.children[0];
    if (mimeType(mimeAlternative) !== 'multipart/alternative' || mimeAlternative.children.length !== 2
      || mimeType(mimeAlternative.children[0]) !== 'text/plain') {
      const describe = (entity) => `${mimeType(entity)} (${entity.children.length} parts)`;
      throw new Error(`SMTP MIME mixed body should begin with a text/plain + related HTML multipart/alternative; got ${describe(mimeAlternative)}: ${mimeAlternative.children.map(describe).join(', ')}`);
    }
    const mimeRelated = mimeAlternative.children[1];
    if (mimeType(mimeRelated) !== 'multipart/related' || mimeRelated.children.length !== 2
      || mimeType(mimeRelated.children[0]) !== 'text/html'
      || mimeType(mimeRelated.children[1]) !== 'image/png') {
      throw new Error('SMTP MIME alternative HTML branch should contain text/html and its inline image in multipart/related');
    }
    if (!(mimeRelated.children[1].headers.get('content-disposition') ?? '').startsWith('inline;')
      || mimeRelated.children[1].headers.get('content-id') !== '<pixel@example.test>'
      || mimeRoot.children[1].headers.get('content-disposition') !== 'attachment; filename="custom-note.txt"'
      || mimeRoot.children[1].headers.get('content-id') !== '<note@custom.test>'
      || mimeRoot.children[1].headers.get('content-type') !== 'text/plain'
      || mimeRoot.children[1].headers.get('x-part-trace') !== 'smtp-first\nsmtp-second') {
      throw new Error('SMTP MIME related/ordinary attachment dispositions or Content-ID were misplaced');
    }
    const foldedMessage = message.replace(/\r\n/g, '');
    for (const expected of [
      'From: <sender@example.test>',
      'To: <sender@example.test>',
      'Subject: SMTP integration\r\n',
      'X-Gotro-Trace: header-integration\r\n',
      'multipart/mixed',
      'multipart/related',
      'filename="custom-note.txt"',
      'Content-Disposition: inline; filename="pixel.png"',
      'Content-ID: <pixel@example.test>',
      Buffer.from('plain body').toString('base64'),
      Buffer.from('<p>hello mail peer</p><br/>\n<br/>\n--<br/>\nSincerely,<br/>\nAutomated Software<br/>\n <sender@example.test>').toString('base64'),
      Buffer.from('attachment-data').toString('base64'),
      Buffer.from('inline-data').toString('base64'),
    ]) {
      if (!foldedMessage.includes(expected.replace(/\r\n/g, ''))) {
        throw new Error(`SMTP MIME message did not contain expected ${expected.slice(0, 60)}`);
      }
    }
    if (/^Bcc:/im.test(message)) throw new Error('SMTP MIME message exposed a Bcc header');
    const rawMessage = trustedPeer.messages[1];
    if (!rawMessage.startsWith('From: sender@example.test\r\n')
      || !rawMessage.includes('To: raw-recipient@example.test\r\n')
      || !rawMessage.includes('Subject: SMTP default From\r\n')
      || !rawMessage.includes(Buffer.from('raw body').toString('base64'))
      || trustedPeer.commands.filter((command) => command === 'MAIL FROM:<sender@example.test>').length !== 6) {
      throw new Error('Goose SendRaw did not default From to the SMTP username in the sent message and envelope');
    }
    const typedAttachmentMessage = parseMIMEEntity(trustedPeer.messages[2]);
    if (mimeType(typedAttachmentMessage) !== 'multipart/mixed' || typedAttachmentMessage.children.length !== 4
      || mimeType(typedAttachmentMessage.children[0]) !== 'text/html'
      || mimeType(typedAttachmentMessage.children[1]) !== 'audio/mpeg'
      || mimeType(typedAttachmentMessage.children[2]) !== 'application/json'
      || mimeType(typedAttachmentMessage.children[3]) !== 'application/zip') {
      throw new Error(`Goose file attachments did not receive Go MIME types: ${typedAttachmentMessage.children.map((part) => part.headers.get('content-type')).join(', ')}`);
    }
    const missingAttachmentMessage = trustedPeer.messages[3];
    if (!missingAttachmentMessage.includes('Subject: Missing attachment\r\n')
      || !missingAttachmentMessage.replace(/\r\n/g, '').includes(Buffer.from('<p>body still sent</p><br/>\n<br/>\n--<br/>\nSincerely,<br/>\nAutomated Software<br/>\n <sender@example.test>').toString('base64'))
      || mimeType(parseMIMEEntity(missingAttachmentMessage)) !== 'text/html'
      || missingAttachmentMessage.includes('missing.txt') || missingAttachmentMessage.includes('multipart/mixed')) {
      throw new Error('Goose did not send the mail while omitting its unreadable attachment');
    }
    const asyncMessage = trustedPeer.messages[4];
    const expectedBackgroundBody = Buffer.from('<p>background BCC</p><br/>\n<br/>\n--<br/>\nSincerely,<br/>\nAutomated Software<br/>\n <sender@example.test>').toString('base64');
    if (!asyncMessage.includes('Subject: Background BCC\r\n') || !asyncMessage.replace(/\r\n/g, '').includes(expectedBackgroundBody)
      || asyncMessage.includes('mutated subject') || asyncMessage.includes('mutated body') || /^Bcc:/im.test(asyncMessage)) {
      throw new Error(`Goose SendBCC background message mismatch: subject=${asyncMessage.includes('Subject: Background BCC\r\n')}, body=${asyncMessage.replace(/\r\n/g, '').includes(expectedBackgroundBody)}, mutated=${asyncMessage.includes('mutated subject') || asyncMessage.includes('mutated body')}, bccHeader=${/^Bcc:/im.test(asyncMessage)}, message=${asyncMessage}`);
    }
    const asyncAttachmentMessage = parseMIMEEntity(trustedPeer.messages[5]);
    if (!trustedPeer.messages[5].includes('Subject: Background BCC attachments\r\n')
      || mimeType(asyncAttachmentMessage) !== 'multipart/mixed' || asyncAttachmentMessage.children.length !== 4
      || mimeType(asyncAttachmentMessage.children[1]) !== 'audio/mpeg'
      || mimeType(asyncAttachmentMessage.children[2]) !== 'application/json'
      || mimeType(asyncAttachmentMessage.children[3]) !== 'application/zip') {
      throw new Error('Goose SendAttachBCC did not preserve BCC and attachment data in its background send');
    }
    if (!trustedPeer.commands.some((command) => command.startsWith('AUTH PLAIN '))) {
      throw new Error('SMTP peer did not receive AUTH PLAIN over STARTTLS');
    }
    if (!mismatchPeer.errors.some((error) => error.includes('bad certificate'))) {
      throw new Error(`mismatched-certificate peer did not observe certificate rejection: ${mismatchPeer.errors.join('; ')}`);
    }
    if (!mismatchPeer.commands.includes('STARTTLS') || mismatchPeer.commands.some((command) => command.startsWith('AUTH PLAIN '))) {
      throw new Error('Goose did not reject the mismatched TLS certificate before authentication');
    }
    console.log('Goose SMTP/MIME local-peer integration: STARTTLS, PLAIN and CRAM-MD5 auth, synchronous/background Bcc, owned background inputs, message/part headers, inline/ordinary attachments, and certificate verification passed');
  } finally {
    if (child && child.exitCode === null && child.signalCode === null) child.kill('SIGKILL');
    if (compiledProgram) rmSync(compiledProgram.directory, { recursive: true, force: true });
    for (const peer of peers) {
      for (const socket of peer.sockets) socket.destroy();
      await new Promise((resolve) => peer.server.close(resolve));
    }
    rmSync(trustedCertificate.directory, { recursive: true, force: true });
    rmSync(mismatchedCertificate.directory, { recursive: true, force: true });
    rmSync(fixtureDirectory, { recursive: true, force: true });
  }
}

function parseMIMEEntity(raw) {
  const separator = raw.indexOf('\r\n\r\n');
  if (separator < 0) throw new Error('SMTP MIME part is missing its header/body separator');
  const headers = new Map();
  let currentName = '';
  for (const line of raw.slice(0, separator).split('\r\n')) {
    if (/^[ \t]/.test(line) && currentName) {
      headers.set(currentName, `${headers.get(currentName)} ${line.trim()}`);
      continue;
    }
    const colon = line.indexOf(':');
    if (colon <= 0) throw new Error(`Malformed SMTP MIME header: ${line.slice(0, 80)}`);
    currentName = line.slice(0, colon).toLowerCase();
    const value = line.slice(colon + 1).trim();
    headers.set(currentName, headers.has(currentName) ? `${headers.get(currentName)}\n${value}` : value);
  }
  const entity = { headers, children: [] };
  const contentType = headers.get('content-type') ?? '';
  const boundary = contentType.match(/(?:^|;)\s*boundary="?([^";\s]+)"?/i)?.[1];
  if (!boundary) return entity;

  const marker = `--${boundary}`;
  const closingMarker = `${marker}--`;
  let currentPart = null;
  const parts = [];
  for (const line of raw.slice(separator + 4).split('\r\n')) {
    if (line === marker || line === closingMarker) {
      if (currentPart !== null) parts.push(currentPart.join('\r\n'));
      if (line === closingMarker) {
        currentPart = null;
        break;
      }
      currentPart = [];
    } else if (currentPart !== null) {
      currentPart.push(line);
    }
  }
  if (currentPart !== null) throw new Error(`SMTP MIME boundary ${boundary} was not closed`);
  entity.children = parts.map(parseMIMEEntity);
  return entity;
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
} else if (operation === 'format-file') {
  const file = process.argv[3];
  if (!file || !portFiles().includes(file)) {
    throw new Error('format-file requires a repository Goose source path');
  }
  invoke(['format', file]);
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
      if (file === 'D/Tt/Tarantool_test.goose') invokeCompiled(file);
      else invoke(['run', file]);
    }
  }
} else if (operation === 'test-file') {
  const file = process.argv[3];
  if (!file || !file.endsWith('_test.goose') || !portFiles().includes(file)) {
    throw new Error('test-file requires a repository Goose *_test.goose path');
  }
  console.log(`Goose check: ${file}`);
  invoke(['check', file]);
  console.log(`Goose run: ${file}`);
  if (file === 'D/Tt/Tarantool_test.goose') invokeCompiled(file);
  else invoke(['run', file]);
} else if (operation === 'test-time-zoneinfo-parity') {
  runZoneinfoParity();
} else if (operation === 'test-time-local-tz-parity') {
  runLocalTZParity();
} else if (operation === 'benchmark-z') {
  const file = 'Z/ZTemplate_benchmark.goose';
  for (let repetition = 1; repetition <= 3; repetition += 1) {
    console.log(`=== Goose JIT Z template repetition ${repetition}/3 ===`);
    invoke(['run', file]);
  }
  const { executable, directory } = buildGooseProgram(file, 'gotro-z-bench-');
  try {
    for (let repetition = 1; repetition <= 3; repetition += 1) {
      console.log(`=== Goose compiled Z template repetition ${repetition}/3 ===`);
      const result = spawnSync(executable, [], { cwd: root, stdio: 'inherit' });
      if (result.error) throw result.error;
      if (result.status !== 0) throw new Error(`Compiled Goose Z template benchmark failed (${result.status})`);
    }
  } finally {
    rmSync(directory, { recursive: true, force: true });
  }
} else if (operation === 'benchmark-any') {
  const file = 'X/Any_benchmark.goose';
  for (let repetition = 1; repetition <= 3; repetition += 1) {
    console.log(`=== Goose JIT repetition ${repetition}/3 ===`);
    invoke(['run', file]);
  }
  const { executable, directory } = buildGooseProgram(file, 'gotro-any-bench-');
  try {
    for (let repetition = 1; repetition <= 3; repetition += 1) {
      console.log(`=== Goose compiled repetition ${repetition}/3 ===`);
      const result = spawnSync(executable, [], { cwd: root, stdio: 'inherit' });
      if (result.error) throw result.error;
      if (result.status !== 0) throw new Error(`Compiled Goose benchmark failed (${result.status})`);
    }
  } finally {
    rmSync(directory, { recursive: true, force: true });
  }
} else if (operation === 'check-any-array-benchmark') {
  invoke(['check', 'X/Any_array_benchmark.goose']);
} else if (operation === 'benchmark-any-array') {
  const file = 'X/Any_array_benchmark.goose';
  for (let repetition = 1; repetition <= 3; repetition += 1) {
    console.log(`=== Goose JIT AnyArray repetition ${repetition}/3 ===`);
    invoke(['run', file]);
  }
  const { executable, directory } = buildGooseProgram(file, 'gotro-any-array-bench-');
  try {
    for (let repetition = 1; repetition <= 3; repetition += 1) {
      console.log(`=== Goose compiled AnyArray repetition ${repetition}/3 ===`);
      const result = spawnSync(executable, [], { cwd: root, stdio: 'inherit' });
      if (result.error) throw result.error;
      if (result.status !== 0) throw new Error(`Compiled Goose AnyArray benchmark failed (${result.status})`);
    }
  } finally {
    rmSync(directory, { recursive: true, force: true });
  }
} else if (operation === 'check-any-array-set-benchmark') {
  invoke(['check', 'X/Any_array_set_benchmark.goose']);
} else if (operation === 'benchmark-any-array-set') {
  const file = 'X/Any_array_set_benchmark.goose';
  for (let repetition = 1; repetition <= 3; repetition += 1) {
    console.log(`=== Goose JIT AnyArray scalar-set repetition ${repetition}/3 ===`);
    invoke(['run', file]);
  }
  const { executable, directory } = buildGooseProgram(file, 'gotro-any-array-set-bench-');
  try {
    for (let repetition = 1; repetition <= 3; repetition += 1) {
      console.log(`=== Goose compiled AnyArray scalar-set repetition ${repetition}/3 ===`);
      const result = spawnSync(executable, [], { cwd: root, stdio: 'inherit' });
      if (result.error) throw result.error;
      if (result.status !== 0) throw new Error(`Compiled Goose AnyArray scalar-set benchmark failed (${result.status})`);
    }
  } finally {
    rmSync(directory, { recursive: true, force: true });
  }
} else if (operation === 'check-any-array-payload-edit-benchmark') {
  invoke(['check', 'X/Any_array_payload_edit_benchmark.goose']);
} else if (operation === 'benchmark-any-array-payload-edit') {
  const file = 'X/Any_array_payload_edit_benchmark.goose';
  for (let repetition = 1; repetition <= 3; repetition += 1) {
    console.log(`=== Goose JIT AnyArray payload-edit repetition ${repetition}/3 ===`);
    invoke(['run', file]);
  }
  const { executable, directory } = buildGooseProgram(file, 'gotro-any-array-payload-edit-bench-');
  try {
    for (let repetition = 1; repetition <= 3; repetition += 1) {
      console.log(`=== Goose compiled AnyArray payload-edit repetition ${repetition}/3 ===`);
      const result = spawnSync(executable, [], { cwd: root, stdio: 'inherit' });
      if (result.error) throw result.error;
      if (result.status !== 0) throw new Error(`Compiled Goose AnyArray payload-edit benchmark failed (${result.status})`);
    }
  } finally {
    rmSync(directory, { recursive: true, force: true });
  }
} else if (operation === 'test-clickhouse-native-integration') {
  await runClickHouseIntegration();
} else if (operation === 'test-clickhouse-http-migration') {
  await runClickHouseHttpMigrationIntegration();
} else if (operation === 'test-clickhouse-http-pool') {
  await runClickHouseHttpPoolIntegration();
} else if (operation === 'test-tarantool-pool') {
  await runTarantoolPoolIntegration();
} else if (operation === 'test-tarantool-migration') {
  await runTarantoolMigrationIntegration();
} else if (operation === 'test-w2-http') {
  await runW2HttpServerIntegration();
} else if (operation === 'test-w2-http-client') {
  await runW2HttpClientIntegration();
} else if (operation === 'test-w2-http-client-socks5') {
  await runW2Socks5Integration();
} else if (operation === 'test-w2-mail') {
  await runW2MailIntegration();
} else if (operation === 'test-crypto-interoperability') {
  runGooseCryptoInteroperability();
} else if (operation === 'test-integration') {
  await runTarantoolIntegration();
  if ((process.exitCode ?? 0) !== 0) process.exit(process.exitCode);
  await runTarantoolPoolIntegration();
  if ((process.exitCode ?? 0) !== 0) process.exit(process.exitCode);
  await runTarantoolMigrationIntegration();
  if ((process.exitCode ?? 0) !== 0) process.exit(process.exitCode);
  await runRedisIntegration();
  if ((process.exitCode ?? 0) !== 0) process.exit(process.exitCode);
  await runRedisPoolIntegration();
  if ((process.exitCode ?? 0) !== 0) process.exit(process.exitCode);
  await runRedisClusterIntegration();
  if ((process.exitCode ?? 0) !== 0) process.exit(process.exitCode);
  await runRedisClusterPoolIntegration();
  if ((process.exitCode ?? 0) !== 0) process.exit(process.exitCode);
  await runRqliteIntegration();
  if ((process.exitCode ?? 0) !== 0) process.exit(process.exitCode);
  await runClickHouseIntegration();
  if ((process.exitCode ?? 0) !== 0) process.exit(process.exitCode);
  await runClickHouseHttpMigrationIntegration();
  if ((process.exitCode ?? 0) !== 0) process.exit(process.exitCode);
  await runClickHouseHttpPoolIntegration();
  if ((process.exitCode ?? 0) !== 0) process.exit(process.exitCode);
  await runMeiliIntegration();
  if ((process.exitCode ?? 0) !== 0) process.exit(process.exitCode);
  await runPostgresIntegration();
  if ((process.exitCode ?? 0) !== 0) process.exit(process.exitCode);
  await runPostgresPoolIntegration();
  if ((process.exitCode ?? 0) !== 0) process.exit(process.exitCode);
  await runElasticsearchIntegration();
  if ((process.exitCode ?? 0) !== 0) process.exit(process.exitCode);
  await runW2HttpServerIntegration();
  if ((process.exitCode ?? 0) !== 0) process.exit(process.exitCode);
  runGooseCryptoInteroperability();
} else if (operation === 'test-postgres-integration') {
  await runPostgresIntegration();
} else if (operation === 'test-postgres-pool') {
  await runPostgresPoolIntegration();
} else if (operation === 'test-meili-integration') {
  await runMeiliIntegration();
} else if (operation === 'test-elasticsearch-integration') {
  await runElasticsearchIntegration();
} else if (operation === 'test-redis') {
  await runRedisIntegration();
} else if (operation === 'test-redis-pool') {
  await runRedisPoolIntegration();
} else if (operation === 'test-redis-cluster') {
  await runRedisClusterIntegration();
} else if (operation === 'test-redis-cluster-pool') {
  await runRedisClusterPoolIntegration();
} else {
  throw new Error('Usage: make goose-version | goose-fetch | goose-check | goose-test | goose-test-integration | goose-test-tarantool-pool | goose-test-tarantool-migration | goose-test-w2-http | goose-test-w2-http-client | goose-test-w2-http-client-socks5 | goose-test-clickhouse-native-integration | goose-test-clickhouse-migration | goose-test-clickhouse-http-pool | goose-test-postgres-integration | goose-test-postgres-pool | goose-test-meili-integration | goose-test-elasticsearch-integration | goose-test-redis | goose-test-redis-pool | goose-test-redis-cluster | test-crypto-interoperability | goose-format | goose-format-file | goose-format-check | benchmark-z-template | benchmark-goose-any | goose-check-any-array-benchmark | benchmark-goose-any-array');
}
