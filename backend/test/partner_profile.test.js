'use strict';

process.env.SUPABASE_URL = '';
process.env.SUPABASE_SECRET_KEY = '';
process.env.JWT_SECRET = 'test-secret';

const test = require('node:test');
const assert = require('node:assert/strict');
const http = require('http');
const jwt = require('jsonwebtoken');
const app = require('../index');
const partnerStore = require('../services/partnerStore');

function startServer() {
  const server = http.createServer(app);
  return new Promise((resolve) => server.listen(0, () => resolve(server)));
}
function baseUrl(server) {
  const { port } = server.address();
  return `http://127.0.0.1:${port}`;
}
function auth(partnerId) {
  const token = jwt.sign({ sub: partnerId, email: 'p@example.com', role: 'partner' }, process.env.JWT_SECRET);
  return { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' };
}

test('PATCH /partner/v1/restaurant/profile updates partner profile', async () => {
  partnerStore.resetForTests();
  const partner = await partnerStore.create({ name: 'Owner', email: 'p@example.com', restaurantName: 'Old', phone: '9999999999', city: 'Chennai' });
  const server = await startServer();
  try {
    const res = await fetch(`${baseUrl(server)}/partner/v1/restaurant/profile`, {
      method: 'PATCH',
      headers: auth(partner.id),
      body: JSON.stringify({ restaurantName: 'Royal Kitchens', city: 'Salem', category: 'Casual Dining', timings: '10 AM – 11 PM', cuisines: 'South Indian', address: 'Anna Nagar' }),
    });
    assert.equal(res.status, 200);
    const body = await res.json();
    assert.equal(body.partner.restaurantName, 'Royal Kitchens');
    assert.equal(body.partner.city, 'Salem');
    assert.equal(body.partner.category, 'Casual Dining');
    assert.equal(body.partner.timings, '10 AM – 11 PM');
    assert.equal(body.partner.cuisines, 'South Indian');
    assert.equal(body.partner.address, 'Anna Nagar');
  } finally {
    server.close();
  }
});
