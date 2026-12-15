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
const verificationStore = require('../services/partnerVerificationStore');
const documentStore = require('../services/partnerDocumentStore');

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

test('partner verification submit/get/admin status', async () => {
  process.env.SUPABASE_URL = '';
  process.env.SUPABASE_SECRET_KEY = '';
  resetSupabaseClient();
  partnerStore.resetForTests(); verificationStore.resetForTests(); documentStore.resetForTests();
  const partner = await partnerStore.create({ name:'Owner', email:'p@example.com', restaurantName:'R', phone:'9999999999', city:'Chennai' });
  const server = await startServer();
  try {
    const base = baseUrl(server);
    const hdr = auth(partner.id);

    const before = await getJson(`${base}/partner/v1/verification`, hdr);
    assert.equal(before.status, 200);
    assert.equal(before.body.status, 'notSubmitted');

    const draft = { ownerName:'Owner', panNumber:'ABCDE1234F', fssaiNumber:'12345678901234', bank:{accountNumber:'1234',ifsc:'HDFC0000001'} };
    const doc = { fileName:'pan.jpg', mime:'image/jpeg', base64: Buffer.from('fake-image').toString('base64') };
    const submit = await postJson(`${base}/partner/v1/verification`, { draft, documents: { pan: doc } }, hdr);
    assert.equal(submit.status, 201);
    assert.equal(submit.body.submission.status, 'pending');
    assert.equal(submit.body.submission.draft.panNumber, 'ABCDE1234F');
    assert.ok(submit.body.submission.submittedAt);

    const afterGet = await getJson(`${base}/partner/v1/verification`, hdr);
    assert.equal(afterGet.status, 200);
    assert.equal(afterGet.body.submission.status, 'pending');

    const admin = await patchJson(`${base}/partner/v1/verification/status`, { partnerId: partner.id, status: 'approved', reviewNotes: 'ok' }, { ...hdr, 'x-admin-key': 'adminkey' });
    assert.equal(admin.status, 200);
    assert.equal(admin.body.submission.status, 'approved');
    assert.equal(admin.body.submission.remarks, 'ok');

    const bad = await postJson(`${base}/partner/v1/verification`, { draft: {}, documents: { pan: { fileName:'x.exe', mime:'application/x-msdownload', base64: Buffer.from('x').toString('base64') } } }, hdr);
    assert.equal(bad.status, 400);
  } finally {
    server.close();
  }
});
