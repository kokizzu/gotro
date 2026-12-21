import assert from 'node:assert/strict';
import { access, readFile, unlink } from 'node:fs/promises';
import { spawnSync } from 'node:child_process';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const projectRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const outputs = [
	'/tmp/gotro-w2-api-client-01a11528.js',
	'/tmp/gotro-w2-api-client-01a11528.d.ts',
];
function run(command, args, options = {}) {
	const result = spawnSync(command, args, { cwd: projectRoot, encoding: 'utf8', ...options });
	if (result.error) throw result.error;
	if (result.status !== 0) {
		throw new Error(`${command} ${args.join(' ')} failed:\n${result.stdout}${result.stderr}`);
	}
	if (result.stdout) process.stdout.write(result.stdout);
}

async function verifyGeneratedFiles() {
	const [javascript, declarations] = await Promise.all(outputs.map(file => readFile(file, 'utf8')));
	if (!javascript.includes('export function createApiClient') || !javascript.includes('parseLosslessJSON')) {
		throw new Error('generated Goose JavaScript client is missing its runtime');
	}
	if (!declarations.includes('export interface ApiGetProfileInput') || !declarations.includes('ApiDomain_LocalProfileInput')) {
		throw new Error('generated Goose TypeScript declarations are missing route or nested model types');
	}
	run(process.execPath, ['--input-type=module', '--check'], { input: javascript });
	const tsc = path.join(projectRoot, 'W2/internal/example1/svelte/node_modules/.bin/tsc');
	run(tsc, ['--noEmit', '--strict', '--target', 'ES2022', '--module', 'ESNext', '--moduleResolution', 'bundler', '--lib', 'ES2022,DOM', outputs[1]]);
	const requests = [];
	const responses = [
		{ ok: true, status: 200, headers: { get: () => 'application/json' }, text: async () => '{"ok":true,"large":9007199254740993}' },
		{ ok: true, status: 200, headers: { get: () => 'application/json' }, text: async () => '{"ok":true}' },
		{ ok: false, status: 400, headers: { get: () => 'application/json' }, text: async () => '{"message":"invalid input"}' },
		{ ok: true, status: 200, headers: { get: () => 'application/json' }, text: async () => '{"ok":true}' },
	];
	const previousFetch = globalThis.fetch;
	try {
		globalThis.fetch = async (url, init) => {
			requests.push({ url, init });
			return responses.shift();
		};
		const moduleUrl = `data:text/javascript;base64,${Buffer.from(javascript).toString('base64')}`;
		const generated = await import(moduleUrl);
		assert.equal(generated.API_ROUTES.GetProfile, '/profiles/:userId/:slug?');
		const controller = new AbortController();
		const result = await generated.api.GetProfile(
			{ userId: 42, slug: 'Ada Lovelace' },
			{ headers: { 'x-request': 'present' }, signal: controller.signal }
		);
		assert.deepEqual(result, { ok: true, large: '9007199254740993' });
		assert.equal(requests[0].url, '/api/profiles/42/Ada%20Lovelace');
		assert.equal(requests[0].init.method, 'POST');
		assert.equal(requests[0].init.credentials, 'same-origin');
		assert.equal(new Headers(requests[0].init.headers).get('x-request'), 'present');
		assert.equal(requests[0].init.signal, controller.signal);
		assert.deepEqual(JSON.parse(requests[0].init.body), { userId: 42, slug: 'Ada Lovelace' });
		await assert.rejects(generated.api.GetProfile({}), /Missing required API path parameter: userId/);
		assert.equal(requests.length, 1, 'missing required route parameters must fail before fetch');
		const custom = generated.createApiClient({ routes: { Optional: '/items/:id?', Fail: '/fail', Write: '/write' } });
		assert.deepEqual(await custom.Optional(), { ok: true });
		assert.equal(requests[1].url, '/api/items');
		await assert.rejects(custom.Fail(), error => {
			assert.equal(error.status, 400);
			assert.deepEqual(error.data, { message: 'invalid input' });
			return true;
		});
		await custom.Write({ positive: 18446744073709551615n, negative: -9223372036854775808n });
		assert.equal(requests[3].init.body, '{"positive":18446744073709551615,"negative":-9223372036854775808}');
		const requestCount = requests.length;
		await assert.rejects(custom.Write({ value: 9007199254740992 }), /unsafe integer Number.*use BigInt/i);
		assert.equal(requests.length, requestCount, 'unsafe integer values must fail before fetch');
		assert.throws(() => generated.createApiClient({ routes: { Bad: 1 } }), /API route Bad must be a string/);
		assert.throws(() => generated.createApiClient({ fetchImpl: null }), /fetchImpl/);
		process.stdout.write('Generated Goose API client runtime checks passed.\n');
	} finally {
		globalThis.fetch = previousFetch;
	}
	process.stdout.write('Generated Goose API client JavaScript and TypeScript checks passed.\n');
}

if (process.argv[2] !== 'run') throw new Error('usage: node scripts/w2_api_client_codegen_verify.mjs run');


for (const output of outputs) {
	try {
		await access(output);
		throw new Error(`refusing to overwrite existing test output ${output}`);
	} catch (error) {
		if (error.code !== 'ENOENT') throw error;
	}
}
process.stdout.write(`Goose codegen test outputs reserved:\n${outputs.map(value => `  ${value}`).join('\n')}\n`);

try {
	run('go', ['test', '-count=1', './W2', '-run', '^TestGenerateFiberCliApiDocsAndGraphql$']);
	run('make', ['-s', 'goose-test-file', 'TEST_FILE=W2/ApiClient_test.goose']);
	await verifyGeneratedFiles();
} finally {
	const existing = [];
	for (const output of outputs) {
		try {
			await access(output);
			existing.push(output);
		} catch (error) {
			if (error.code !== 'ENOENT') throw error;
		}
	}
	if (existing.length > 0) {
		process.stdout.write(`Removing task-owned generated test outputs:\n${existing.map(value => `  ${value}`).join('\n')}\n`);
		for (const output of existing) await unlink(output);
	}
}
