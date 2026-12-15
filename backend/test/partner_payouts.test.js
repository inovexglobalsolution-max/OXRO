'use strict';

process.env.SUPABASE_URL = '';
process.env.SUPABASE_SECRET_KEY = '';
process.env.JWT_SECRET = 'test-secret';
process.env.ADMIN_API_KEY = 'adminkey';

const test = require('node:test');
const assert = require('node:assert/strict');
const http = require('http');
const jwt = require('jsonwebtoken');
const app = require('../index');
const { resetSupabaseClient } = require('../config/supabase');
const partnerStore = require('../services/partnerStore');

function startServer() { const server = http.createServer(app); return new Promise((resolve) => server.listen(0, () => resolve(server))); }
function baseUrl(server) { return `http://127.0.0.1:${server.address().port}`; }
function auth(partnerId) { const token = jwt.sign({ sub: partnerId, email: 'p@example.com', role: 'partner' }, process.env.JWT_SECRET); return { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' }; }
async function j(method, url, body, headers={}) { const res = await fetch(url, { method, headers: { 'Content-Type':'application/json', ...headers }, body: body===undefined?undefined:JSON.stringify(body) }); return { status: res.status, body: await res.json() }; }

test('partner payouts list and admin seed', async () => {
  process.env.SUPABASE_URL=''; process.env.SUPABASE_SECRET_KEY=''; resetSupabaseClient(); partnerStore.resetForTests();
  const partner = await partnerStore.create({ name:'Owner', email:'p@example.com', restaurantName:'R', phone:'9999999999', city:'Chennai' });
  const server = await startServer();
  try {
    const base = baseUrl(server); const hdr = auth(partner.id);
    const before = await j('GET', `${base}/partner/v1/payouts`, undefined, hdr);
    assert.equal(before.status, 200);
    assert.deepEqual(before.body.payouts, []);

    const seed = await j('POST', `${base}/partner/v1/payouts`, { partnerId: partner.id, payout: { amountPaise: 2418000, utr: 'UTR1', settledAt: '2026-12-01T10:00:00.000Z' } }, { ...hdr, 'x-admin-key': 'adminkey' });
    assert.equal(seed.status, 201);

    const after = await j('GET', `${base}/partner/v1/payouts`, undefined, hdr);
    assert.equal(after.status, 200);
    assert.equal(after.body.payouts.length, 1);
    assert.equal(after.body.payouts[0].utr, 'UTR1');
    assert.equal(after.body.payouts[0].amountPaise, 2418000);
  } finally { server.close(); }
});
