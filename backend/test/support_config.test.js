'use strict';

process.env.SUPABASE_URL = '';
process.env.SUPABASE_SECRET_KEY = '';
process.env.JWT_SECRET = 'test-secret';
process.env.SUPPORT_EMAIL = 'help@oxro.in';
process.env.SUPPORT_PHONE = '+919999999999';

const test = require('node:test');
const assert = require('node:assert/strict');
const http = require('http');
const app = require('../index');

function startServer() { const server = http.createServer(app); return new Promise((resolve) => server.listen(0, () => resolve(server))); }
function baseUrl(server) { return `http://127.0.0.1:${server.address().port}`; }

test('GET /support/config returns env-driven config', async () => {
  const server = await startServer();
  try {
    const res = await fetch(`${baseUrl(server)}/support/config`);
    assert.equal(res.status, 200);
    const body = await res.json();
    assert.equal(body.config.supportEmail, 'help@oxro.in');
    assert.equal(body.config.supportPhone, '+919999999999');
    assert.equal(typeof body.config.privacyUrl, 'string');
  } finally { server.close(); }
});
