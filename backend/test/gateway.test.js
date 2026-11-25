'use strict';

process.env.SUPABASE_URL = '';
process.env.SUPABASE_SECRET_KEY = '';
process.env.OXRO_MERCHANT_VPA = '6383737008@hdfc';

const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');

let server;
let base;

before(async () => {
  const app = require('../index');
  server = http.createServer(app);
  await new Promise((resolve) => server.listen(0, resolve));
  base = `http://127.0.0.1:${server.address().port}`;
});

after(() => new Promise((resolve) => server.close(resolve)));

test('gateway config exposes the configured merchant VPA', async () => {
  const res = await fetch(base + '/checkout/gateway');
  assert.equal(res.status, 200);
  const data = await res.json();
  assert.equal(data.merchantVpa, '6383737008@hdfc');
  assert.equal(data.merchantName, 'OXRO');
});
