'use strict';

const crypto = require('crypto');

function safeEqual(a, b) {
  const left = Buffer.from(String(a));
  const right = Buffer.from(String(b));
  if (left.length !== right.length) return false;
  return crypto.timingSafeEqual(left, right);
}

function verify(rawBody, headers, secret) {
  if (!secret) return false;
  const signature = String((headers && headers['sarvam-signature']) || '');
  const timestamp = String((headers && headers['sarvam-timestamp']) || '');
  if (!signature || !timestamp || !/^\d+$/.test(timestamp)) return false;
  const millis = Number(timestamp) * (timestamp.length <= 10 ? 1000 : 1);
  if (!Number.isFinite(millis) || Math.abs(Date.now() - millis) > 5 * 60 * 1000) {
    return false;
  }
  const hmac = crypto.createHmac('sha256', secret).update(`${timestamp}.`);
  hmac.update(Buffer.isBuffer(rawBody) ? rawBody : String(rawBody || ''));
  const expected = hmac.digest();
  return safeEqual(expected.toString('hex'), signature) ||
    safeEqual(expected.toString('base64'), signature);
}

module.exports = { verify, safeEqual };
