'use strict';

process.env.SUPABASE_URL = '';
process.env.SUPABASE_SECRET_KEY = '';
process.env.JWT_SECRET = 'test-secret';

const test = require('node:test');
const assert = require('node:assert/strict');
const http = require('http');
const app = require('../index');
const { resetSupabaseClient } = require('../config/supabase');
const partnerStore = require('../services/partnerStore');
const emailAuth = require('../services/emailAuth');

function startServer() { const server = http.createServer(app); return new Promise((resolve) => server.listen(0, () => resolve(server))); }
function baseUrl(server) { return `http://127.0.0.1:${server.address().port}`; }

test('forgot-password sends otp for known partner and rejects unknown/bad email', async () => {
  process.env.SUPABASE_URL = '';
  process.env.SUPABASE_SECRET_KEY = '';
  resetSupabaseClient();
  partnerStore.resetForTests();
  emailAuth.setClientForTests({ auth: { signInWithOtp: async () => ({ error: null }) } });
  const server = await startServer();
  try {
    const base = baseUrl(server);
    await partnerStore.create({ name:'Owner', email:'p@example.com', restaurantName:'R', phone:'9999999999', city:'Chennai' });

    const ok = await fetch(`${base}/partner/v1/auth/forgot-password`, { method:'POST', headers:{'Content-Type':'application/json'}, body: JSON.stringify({ email:'p@example.com' }) });
    const okBody = await ok.json();
    assert.equal(ok.status, 200);
    assert.equal(okBody.sent, true);

    const missing = await fetch(`${base}/partner/v1/auth/forgot-password`, { method:'POST', headers:{'Content-Type':'application/json'}, body: JSON.stringify({ email:'none@example.com' }) });
    assert.equal(missing.status, 404);

    const bad = await fetch(`${base}/partner/v1/auth/forgot-password`, { method:'POST', headers:{'Content-Type':'application/json'}, body: JSON.stringify({ email:'bad' }) });
    assert.equal(bad.status, 400);
  } finally {
    emailAuth.resetForTests();
    server.close();
  }
});
