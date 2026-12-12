import assert from 'node:assert/strict';

const requests = [];
const jsonResponse = (body, { ok = true, status = 200 } = {}) => ({
	ok,
	status,
	headers: { get: () => 'application/json; charset=utf-8' },
	text: async () => body,
});
const responses = [
	jsonResponse('{"healthy":true}'),
	jsonResponse('{"ok":true}'),
	jsonResponse('{"optional":true}'),
	jsonResponse('{"message":"invalid input"}', { ok: false, status: 400 }),
];

globalThis.fetch = async (url, options) => {
	requests.push({ url, options });
	return responses.shift();
};

const { API_ROUTES, api, createApiClient } = await import('./api-client.js');
assert.equal(API_ROUTES.Health, '/Health');

assert.deepEqual(await api.Health({ debug: false }), { healthy: true });
assert.equal(requests[0].url, '/api/Health');
assert.equal(requests[0].options.method, 'POST');
assert.equal(requests[0].options.credentials, 'same-origin');
assert.deepEqual(JSON.parse(requests[0].options.body), { debug: false });

const client = createApiClient({
	baseUrl: '/api/',
	routes: {
		Health: '/Health',
		Echo: '/echo/:userId-:slug',
		Optional: '/v1/items/:id?',
		Fail: '/Fail',
	},
	headers: { 'x-client-test': 'present', 'x-override': 'client' },
	fetchImpl: globalThis.fetch,
});

const requestController = new AbortController();
assert.deepEqual(
	await client.Echo(
		{ userId: 42, slug: 'Ada Lovelace', count: 3 },
		{
			headers: { 'x-call-only': 'request', 'X-Override': 'per-call' },
			signal: requestController.signal,
		}
	),
	{ ok: true }
);
assert.equal(requests[1].url, '/api/echo/42-Ada%20Lovelace');
const callHeaders = new Headers(requests[1].options.headers);
assert.equal(callHeaders.get('x-client-test'), 'present');
assert.equal(callHeaders.get('x-call-only'), 'request');
assert.equal(callHeaders.get('x-override'), 'per-call', 'per-call headers override client defaults');
assert.equal(requests[1].options.signal, requestController.signal);

assert.deepEqual(await client.Optional(), { optional: true });
assert.equal(requests[2].url, '/api/v1/items');

await assert.rejects(client.Echo({ userId: 42 }), /Missing required API path parameter: slug/);
assert.equal(requests.length, 3, 'missing path parameters must fail before fetch');

await assert.rejects(client.Health({}, []), /request options must be an object/);
assert.equal(requests.length, 3, 'invalid request options must fail before fetch');

await assert.rejects(client.Fail(), error => {
	assert.equal(error.status, 400);
	assert.deepEqual(error.data, { message: 'invalid input' });
	return true;
});

const losslessClient = createApiClient({
	routes: { Numbers: '/Numbers' },
	fetchImpl: async () => jsonResponse(
		'{"safe":9007199254740991,"large":9007199254740993,"negative":-9223372036854775808,"nested":[18446744073709551615],"decimal":1.25,"text":"18446744073709551615"}'
	),
});
const numbers = await losslessClient.Numbers();
assert.equal(numbers.safe, 9007199254740991);
assert.equal(numbers.large, '9007199254740993');
assert.equal(numbers.negative, '-9223372036854775808');
assert.deepEqual(numbers.nested, ['18446744073709551615']);
assert.equal(numbers.decimal, 1.25);
assert.equal(numbers.text, '18446744073709551615');

const bigintRequests = [];
const bigintClient = createApiClient({
	routes: { Write: '/Write' },
	fetchImpl: async (url, options) => {
		bigintRequests.push({ url, options });
		return jsonResponse('{"ok":true}');
	},
});
await bigintClient.Write({ positive: 18446744073709551615n, negative: -9223372036854775808n });
assert.equal(bigintRequests[0].options.body, '{"positive":18446744073709551615,"negative":-9223372036854775808}');
await assert.rejects(bigintClient.Write({ value: 9007199254740992 }), /unsafe integer Number.*use BigInt/i);
assert.equal(bigintRequests.length, 1, 'unsafe numeric requests must fail before fetch');

const abortController = new AbortController();
const abortingClient = createApiClient({
	routes: { Wait: '/Wait' },
	fetchImpl: (_url, options) =>
		new Promise((_resolve, reject) => {
			options.signal.addEventListener('abort', () => reject(new DOMException('Aborted', 'AbortError')), { once: true });
		}),
});
const pendingRequest = abortingClient.Wait({}, { signal: abortController.signal });
abortController.abort();
await assert.rejects(pendingRequest, error => error.name === 'AbortError');

console.log('generated W2 JavaScript API client checks passed');
