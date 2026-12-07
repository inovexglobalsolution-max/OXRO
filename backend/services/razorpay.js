'use strict';

/**
 * Thin Razorpay REST wrapper (orders + payments) using the server-side
 * key pair from the environment. The key secret never leaves this process.
 *
 * `fetchImpl` is swappable so tests can stub Razorpay without touching the
 * global fetch the test harness itself uses.
 */

const API_BASE = 'https://api.razorpay.com/v1';

let fetchImpl = globalThis.fetch;

function setFetchForTests(fn) {
  fetchImpl = fn || globalThis.fetch;
}

function isConfigured() {
  return Boolean(process.env.RAZORPAY_KEY_ID && process.env.RAZORPAY_KEY_SECRET);
}

function authHeader() {
  const keyId = process.env.RAZORPAY_KEY_ID;
  const keySecret = process.env.RAZORPAY_KEY_SECRET;
  if (!keyId || !keySecret) return null;
  return `Basic ${Buffer.from(`${keyId}:${keySecret}`).toString('base64')}`;
}

/**
 * @returns {Promise<{ok: boolean, status: number, data: object}>}
 * @throws {{code: 'not_configured'|'unreachable'}}
 */
async function call(path, { method = 'GET', body, query } = {}) {
  const auth = authHeader();
  if (!auth) {
    const err = new Error('Razorpay is not configured on the server');
    err.code = 'not_configured';
    throw err;
  }
  let url = `${API_BASE}${path}`;
  if (query && typeof query === 'object') {
    const qs = new URLSearchParams();
    for (const [k, v] of Object.entries(query)) {
      if (v !== undefined && v !== null && v !== '') qs.set(k, String(v));
    }
    const s = qs.toString();
    if (s) url += `?${s}`;
  }
  let res;
  try {
    res = await fetchImpl(url, {
      method,
      headers: { 'Content-Type': 'application/json', Authorization: auth },
      body: body === undefined ? undefined : JSON.stringify(body),
    });
  } catch (_) {
    const err = new Error('Could not reach Razorpay');
    err.code = 'unreachable';
    throw err;
  }
  const data = await res.json().catch(() => ({}));
  return { ok: res.ok, status: res.status, data };
}

/** Creates a Razorpay order. `notes` lands on the order for reconciliation. */
function createOrder({ amountPaise, receipt, notes } = {}) {
  return call('/orders', {
    method: 'POST',
    body: {
      amount: amountPaise,
      currency: 'INR',
      receipt,
      payment_capture: 1,
      ...(notes ? { notes } : {}),
    },
  });
}

/** Fetches a payment (amount, order_id, status) — the authoritative record. */
function getPayment(paymentId) {
  return call(`/payments/${encodeURIComponent(paymentId)}`);
}

/** Creates a card token. PAN/CVV must never be logged or persisted by callers. */
function createToken({ number, expiryMonth, expiryYear, cvv, name, contact, email } = {}) {
  return call('/tokens', {
    method: 'POST',
    body: {
      contact: contact || '9999999999',
      email: email || 'customer@oxro.in',
      method: 'card',
      card: {
        number,
        expiry_month: String(expiryMonth),
        expiry_year: String(expiryYear),
        cvv,
        name: name || 'OXRO Customer',
      },
      authentication: { authentication_channel: 'browser' },
    },
  });
}

function createCustomer({ name, email, contact, notes, fail_existing = 0 } = {}) {
  return call('/customers', {
    method: 'POST',
    body: { name, email, contact, notes, fail_existing },
  });
}

function fetchCustomers({ email, contact, count = 100 } = {}) {
  return call('/customers', { method: 'GET', query: { email, contact, count } });
}

function fetchCustomerTokens(customerId) {
  return call(`/customers/${encodeURIComponent(customerId)}/tokens`);
}

function deleteCustomerToken(customerId, tokenId) {
  return call(
    `/customers/${encodeURIComponent(customerId)}/tokens/${encodeURIComponent(tokenId)}`,
    { method: 'DELETE' },
  );
}

module.exports = {
  isConfigured,
  createOrder,
  getPayment,
  createToken,
  createCustomer,
  fetchCustomers,
  fetchCustomerTokens,
  deleteCustomerToken,
  setFetchForTests,
};
