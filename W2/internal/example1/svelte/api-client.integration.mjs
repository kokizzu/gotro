import assert from 'node:assert/strict';
import { createApiClient } from './api-client.js';

const baseUrl = process.env.W2_API_BASE_URL;
assert.ok(baseUrl, 'W2_API_BASE_URL must point to the example API prefix');

const api = createApiClient({ baseUrl });
const health = await api.Health();

assert.equal(typeof health, 'object');
assert.equal(typeof health.cpuPercent, 'number');
assert.equal(typeof health.ramPercent, 'number');
assert.equal(typeof health.diskPercent, 'number');
assert.equal(health.status ?? 0, 0);

console.log('generated W2 client reached the live example Fiber Health route');
