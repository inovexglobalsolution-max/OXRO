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

function startServer() {
  const server = http.createServer(app);
  return new Promise((resolve) => server.listen(0, () => resolve(server)));
}
function baseUrl(server) { return `http://127.0.0.1:${server.address().port}`; }
function auth(partnerId) {
  const token = jwt.sign({ sub: partnerId, email: 'p@example.com', role: 'partner' }, process.env.JWT_SECRET);
  return { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' };
}
async function postJson(url, body, headers = {}) {
  const res = await fetch(url, { method: 'POST', headers: { 'Content-Type': 'application/json', ...headers }, body: JSON.stringify(body) });
  return { status: res.status, body: await res.json() };
}
async function getJson(url, headers = {}) {
  const res = await fetch(url, { headers });
  return { status: res.status, body: await res.json() };
}
async function patchJson(url, body, headers = {}) {
  const res = await fetch(url, { method: 'PATCH', headers: { 'Content-Type': 'application/json', ...headers }, body: JSON.stringify(body) });
  return { status: res.status, body: await res.json() };
}

test('partner bank change submit/get/admin approve', async () => {
  process.env.SUPABASE_URL = '';
  process.env.SUPABASE_SECRET_KEY = '';
  resetSupabaseClient();
  partnerStore.resetForTests();
  const partner = await partnerStore.create({ name:'Owner', email:'p@example.com', restaurantName:'R', phone:'9999999999', city:'Chennai' });
  const server = await startServer();
  try {
    const base = baseUrl(server);
    const hdr = auth(partner.id);

    const before = await getJson(`${base}/partner/v1/bank-change`, hdr);
    assert.equal(before.status, 200);
    assert.equal(before.body.request, null);

    const submit = await postJson(`${base}/partner/v1/bank-change`, {
      accountHolder: 'Royal Kitchens',
      bankName: 'HDFC Bank',
      accountNumber: '123456789012',
      accountConfirm: '123456789012',
      accountType: 'Current Account',
      ifsc: 'HDFC0001842',
      branch: 'Anna Nagar',
      reason: 'Business account',
      proof: { fileName: 'cheque.jpg', mime: 'image/jpeg', base64: Buffer.from('proof').toString('base64') },
    }, hdr);
    assert.equal(submit.status, 201);
    assert.equal(submit.body.request.status, 'pending');
    assert.equal(submit.body.request.accountLast4, '9012');

    const admin = await patchJson(`${base}/partner/v1/bank-change/status`, {
      partnerId: partner.id, status: 'approved', reviewNotes: 'ok'
    }, { ...hdr, 'x-admin-key': 'adminkey' });
    assert.equal(admin.status, 200);
    assert.equal(admin.body.request.status, 'approved');
    assert.equal(admin.body.activeBank.ifsc, 'HDFC0001842');
    assert.equal(admin.body.activeBank.accountLast4, '9012');
  } finally {
    server.close();
  }
});
