'use strict';

/**
 * PayU S2S UPI Intent helper.
 *
 * - Generates request hash (server-only salt).
 * - Calls PayU payment API to get `intentURIData` for UPI intent.
 * - Verifies transactions via PayU verify_payment API (authoritative).
 * - Validates reverse hash when present (webhook/callback).
 *
 * All network calls go through a swappable fetch for tests.
 */

const crypto = require('crypto');

const SANDBOX_PAY_URL = 'https://test.payu.in/_payment';
const PROD_PAY_URL = 'https://secure.payu.in/_payment';
const SANDBOX_VERIFY_URL = 'https://test.payu.in/merchant/postservice?form=2';
const PROD_VERIFY_URL = 'https://info.payu.in/merchant/postservice?form=2';

let fetchImpl = globalThis.fetch;
function setFetchForTests(fn) { fetchImpl = fn || globalThis.fetch; }

function mode() { return String(process.env.PAYU_MODE || 'sandbox').toLowerCase() === 'production' ? 'production' : 'sandbox'; }
function isConfigured() { return Boolean(process.env.PAYU_KEY && process.env.PAYU_SALT); }
function key() { return String(process.env.PAYU_KEY || ''); }
function salt() { return String(process.env.PAYU_SALT || ''); }
function payUrl() { return mode() === 'production' ? PROD_PAY_URL : SANDBOX_PAY_URL; }
function verifyUrl() { return mode() === 'production' ? PROD_VERIFY_URL : SANDBOX_VERIFY_URL; }

function sha512(value) { return crypto.createHash('sha512').update(String(value)).digest('hex'); }
function safeEqualHex(a, b) {
  const aa = Buffer.from(String(a || '').toLowerCase(), 'utf8');
  const bb = Buffer.from(String(b || '').toLowerCase(), 'utf8');
  if (aa.length !== bb.length || aa.length === 0) return false;
  return crypto.timingSafeEqual(aa, bb);
}

function requestHash({ txnid, amount, productinfo, firstname, email, udf1 = '', udf2 = '', udf3 = '', udf4 = '', udf5 = '' }) {
  // sha512(key|txnid|amount|productinfo|firstname|email|udf1|udf2|udf3|udf4|udf5||||||SALT)
  const parts = [key(), txnid, amount, productinfo, firstname, email, udf1, udf2, udf3, udf4, udf5, '', '', '', '', '', salt()];
  return sha512(parts.join('|'));
}

function verifyApiHash({ command = 'verify_payment', var1 }) {
  // sha512(key|command|var1|salt)
  return sha512([key(), command, var1, salt()].join('|'));
}

/**
 * Reverse hash validation for PayU response/webhook.
 * Format: sha512(SALT|status||||||udf5|udf4|udf3|udf2|udf1|email|firstname|productinfo|amount|txnid|key)
 * Additional udf6..udf10 may be present in some integrations; we support the
 * common form and also accept when hash is absent (then API verify is required).
 */
function reverseHashValid(payload = {}) {
  const received = String(payload.hash || payload.HASH || '').toLowerCase();
  if (!received) return { present: false, valid: false };
  const status = String(payload.status ?? '');
  const udf5 = String(payload.udf5 ?? '');
  const udf4 = String(payload.udf4 ?? '');
  const udf3 = String(payload.udf3 ?? '');
  const udf2 = String(payload.udf2 ?? '');
  const udf1 = String(payload.udf1 ?? '');
  const email = String(payload.email ?? '');
  const firstname = String(payload.firstname ?? '');
  const productinfo = String(payload.productinfo ?? '');
  const amount = String(payload.amount ?? '');
  const txnid = String(payload.txnid ?? '');
  const base = [salt(), status, '', '', '', '', '', udf5, udf4, udf3, udf2, udf1, email, firstname, productinfo, amount, txnid, key()].join('|');
  const expected = sha512(base);
  return { present: true, valid: safeEqualHex(expected, received) };
}

function formEncode(obj) {
  return new URLSearchParams(Object.entries(obj).map(([k, v]) => [k, String(v ?? '')])).toString();
}

async function postForm(url, body) {
  let res;
  try {
    res = await fetchImpl(url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded', Accept: 'application/json' },
      body: formEncode(body),
    });
  } catch (_) {
    const err = new Error('Could not reach PayU');
    err.code = 'unreachable';
    throw err;
  }
  const text = await res.text();
  let data = {};
  try { data = JSON.parse(text); } catch (_) { data = { raw: text }; }
  return { ok: res.ok, status: res.status, data, text };
}

/**
 * Creates a UPI Intent request (S2S). Returns intentURIData when available.
 * PayU may return a JSON with result.intentURIData / metaData.intentURIData.
 */
async function createUpiIntent({ txnid, amountRupees, productinfo, firstname, email, phone, surl, furl, notifyurl, upiAppName, udf1 = '', udf2 = '', udf3 = '', udf4 = '', udf5 = '' }) {
  if (!isConfigured()) {
    const err = new Error('PayU is not configured on the server');
    err.code = 'not_configured';
    throw err;
  }
  const amount = Number(amountRupees).toFixed(2);
  const hash = requestHash({ txnid, amount, productinfo, firstname, email, udf1, udf2, udf3, udf4, udf5 });
  const body = {
    key: key(),
    txnid,
    amount,
    productinfo,
    firstname,
    email,
    phone,
    surl,
    furl,
    hash,
    pg: 'UPI',
    bankcode: 'INTENT',
    txn_s2s_flow: '4',
    s2s_client_ip: '127.0.0.1',
    s2s_device_info: 'Dalvik/2.1.0 (Linux; U; Android 13; OXRO)',
    udf1, udf2, udf3, udf4, udf5,
    ...(notifyurl ? { notifyurl } : {}),
    ...(upiAppName ? { upiAppName } : {}),
  };
  const result = await postForm(payUrl(), body);
  const d = result.data || {};
  const intentUriData = d?.result?.intentURIData || d?.result?.intentURI || d?.metaData?.intentURIData || d?.intentURIData || null;
  const referenceId = d?.result?.referenceId || d?.referenceId || d?.mihpayid || null;
  return { ok: result.ok, status: result.status, data: d, intentUriData, referenceId, txnid, amountPaise: Math.round(Number(amountRupees) * 100) };
}

/**
 * Authoritative status lookup via verify_payment.
 * Returns normalized status: success|pending|failure|not_found|error.
 */
async function verifyTransaction(txnid) {
  if (!isConfigured()) {
    const err = new Error('PayU is not configured on the server');
    err.code = 'not_configured';
    throw err;
  }
  const command = 'verify_payment';
  const hash = verifyApiHash({ command, var1: txnid });
  const result = await postForm(verifyUrl(), { key: key(), command, hash, var1: txnid });
  const d = result.data || {};
  const details = d?.transaction_details?.[txnid] || null;
  const apiStatus = Number(d?.status);
  if (!result.ok || apiStatus === 0) {
    return { ok: false, status: 'error', data: d, details, error: d?.msg || 'verify_failed' };
  }
  if (!details) {
    return { ok: true, status: 'not_found', data: d, details: null };
  }
  const raw = String(details.status || '').toLowerCase();
  let normalized = 'pending';
  if (raw === 'success') normalized = 'success';
  else if (raw === 'failure' || raw === 'failed') normalized = 'failure';
  else if (raw === 'pending' || raw === 'in progress') normalized = 'pending';
  return { ok: true, status: normalized, data: d, details };
}

module.exports = {
  setFetchForTests,
  isConfigured,
  mode,
  requestHash,
  verifyApiHash,
  reverseHashValid,
  createUpiIntent,
  verifyTransaction,
};
