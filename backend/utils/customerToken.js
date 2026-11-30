'use strict';

const jwt = require('jsonwebtoken');

function issueCustomerToken(customerId, { days = 7 } = {}) {
  const secret = process.env.JWT_SECRET;
  if (!secret) throw new Error('JWT_SECRET is not configured');
  const accessToken = jwt.sign(
    { cid: customerId, typ: 'customer' },
    secret,
    { expiresIn: `${days}d` },
  );
  const refreshToken = jwt.sign(
    { cid: customerId, typ: 'customer_refresh' },
    secret,
    { expiresIn: '30d' },
  );
  return { accessToken, refreshToken };
}

function verifyCustomerToken(token) {
  const secret = process.env.JWT_SECRET;
  if (!secret || typeof token !== 'string' || !token) return null;
  try {
    const payload = jwt.verify(token, secret);
    if (payload.typ !== 'customer') return null;
    if (typeof payload.cid !== 'string' || !payload.cid) return null;
    return payload.cid;
  } catch (_) {
    return null;
  }
}

module.exports = { issueCustomerToken, verifyCustomerToken };
