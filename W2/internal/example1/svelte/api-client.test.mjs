import assert from 'node:assert/strict';

const requests = [];
const responses = [
	{
		ok: true,
		status: 200,
		headers: { get: () => 'application/json; charset=utf-8' },
		json: async () => ({ healthy: true }),
	},
	{
		ok: true,
		status: 200,
		headers: { get: () => 'application/json' },
		json: async () => ({ ok: true }),
	},
	{
		ok: true,
		status: 200,
		headers: { get: () => 'application/json' },
		json: async () => ({ optional: true }),
	},
	{
		ok: false,
		status: 400,
		statusText: 'Bad Request',
		headers: { get: () => 'application/json' },
		json: async () => ({ message: 'invalid input' }),
	},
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
	headers: { 'x-client-test': 'present' },
	fetchImpl: globalThis.fetch,
});

assert.deepEqual(await client.Echo({ userId: 42, slug: 'Ada Lovelace', count: 3 }), { ok: true });
assert.equal(requests[1].url, '/api/echo/42-Ada%20Lovelace');
assert.equal(requests[1].options.headers['x-client-test'], 'present');

assert.deepEqual(await client.Optional(), { optional: true });
assert.equal(requests[2].url, '/api/v1/items');

await assert.rejects(client.Echo({ userId: 42 }), /Missing required API path parameter: slug/);
assert.equal(requests.length, 3, 'missing path parameters must fail before fetch');

await assert.rejects(client.Fail(), error => {
	assert.equal(error.status, 400);
	assert.deepEqual(error.data, { message: 'invalid input' });
	return true;
});

console.log('generated W2 JavaScript API client checks passed');
