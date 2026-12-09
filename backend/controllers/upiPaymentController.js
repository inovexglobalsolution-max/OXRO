'use strict';

const crypto = require('crypto');
const payu = require('../services/payu');
const upiAttemptStore = require('../services/upiAttemptStore');
const partnerNotificationStore = require('../services/partnerNotificationStore');
const orderStore = require('../services/orderStore');
const cartStore = require('../services/cartStore');
const pricingStore = require('../services/pricingStore');
const catalogStore = require('../services/catalogStore');
const { calculateBill, toLegacyBill } = require('../services/billCalculator');
const { newOrderId, nowIso } = require('../utils/ids');

const METHODS = new Set(['upi', 'card', 'wallet', 'cod']);

function isNonNegInt(v) { return Number.isInteger(v) && v >= 0; }
function clean(v, max = 200) { return v === null || v === undefined ? '' : String(v).trim().slice(0, max); }
function makeTxnId() { return `oxrou${Date.now().toString(36)}${crypto.randomBytes(4).toString('hex')}`; }

function publicBaseUrl(req) {
  const env = String(process.env.BASE_URL || '').trim();
  if (env) return env.replace(/\/$/, '');
  const proto = req.headers['x-forwarded-proto'] || req.protocol || 'https';
  const host = req.headers['x-forwarded-host'] || req.headers.host;
  return `${proto}://${host}`;
}

async function computeBillFromBody(body) {
  const products = Array.isArray(body.products) ? body.products : [];
  if (products.length === 0) return { error: 'products must not be empty' };
  for (const p of products) {
    if (!p || p.id == null || !isNonNegInt(Number(p.price))) {
      return { error: 'Every product needs an id and a valid price' };
    }
  }
  const paymentMethod = 'upi';
  const distanceKm = Number(body.distanceKm);
  if (!Number.isFinite(distanceKm) || distanceKm < 0) {
    return { error: 'distanceKm must be a non-negative number' };
  }
  const tipPaise = Math.max(0, Math.round(Number(body.tipPaise) || 0));
  const discountPaise = Math.max(0, Math.round(Number(body.discountPaise) || 0));
  const donationPaise = Math.max(0, Math.round(Number(body.donationPaise) || 0));
  const cfg = await pricingStore.get();
  const billSummary = calculateBill({
    itemSubtotalPaise: products.reduce((sum, p) => sum + Number(p.price) * 100, 0),
    distanceKm,
    paymentMethod,
    config: cfg,
    tipPaise,
    discountPaise,
    packagingPaise: Math.max(0, Math.round(Number(body.packagingPaise) || 0)),
    restaurantFoodGstBps:
      (await catalogStore.asyncFoodGstBps(body.restaurantId)) ?? body.restaurantFoodGstBps,
  });
  const amountPaise = billSummary.finalAmountPayablePaise + donationPaise;
  const bill = toLegacyBill(billSummary, { tipPaise, discountPaise, donationPaise });
  return { products, distanceKm, tipPaise, discountPaise, donationPaise, billSummary, bill, amountPaise, restaurantId: body.restaurantId || null, restaurantName: body.restaurantName || null, instructions: body.instructions || null, cutleryOptIn: body.cutleryOptIn === undefined ? null : !!body.cutleryOptIn, deliveryAddressSnapshot: body.deliveryAddressSnapshot || null };
}

function amountMatches(details, expectedPaise) {
  if (!details) return false;
  const amt = details.amount ?? details.amt ?? details.transaction_amount;
  const paise = Math.round(Number(amt) * 100);
  return Number.isFinite(paise) && paise === Math.round(Number(expectedPaise));
}

async function finalizeVerifiedSuccess(attempt, details, source) {
  const cur = await upiAttemptStore.get(attempt.txnid);
  if (!cur) return { error: 'attempt_not_found' };
  if (cur.status === 'success' && cur.order_id) {
    const order = await orderStore.get(cur.order_id);
    return { attempt: cur, order, duplicate: true };
  }
  if (cur.status === 'failed' || cur.status === 'cancelled') {
    return { attempt: cur, error: 'attempt_closed' };
  }
  // Verify amount/currency/txnid match.
  if (!amountMatches(details, cur.amount_paise)) {
    await upiAttemptStore.update(cur.txnid, { status: 'verification_required', error_code: 'amount_mismatch' });
    return { error: 'amount_mismatch' };
  }
  if (String(details.txnid || cur.txnid) !== String(cur.txnid)) {
    await upiAttemptStore.update(cur.txnid, { status: 'verification_required', error_code: 'txnid_mismatch' });
    return { error: 'txnid_mismatch' };
  }
  // Create order once.
  const meta = cur.meta || {};
  const orderId = cur.order_ref || newOrderId();
  const existing = await orderStore.get(orderId);
  let order = existing;
  if (!existing) {
    const ts = nowIso();
    const created = await orderStore.create({
      id: orderId,
      customerId: cur.customer_id,
      date: 'Today',
      createdAt: ts,
      updatedAt: ts,
      status: 'processing',
      products: meta.products || [],
      restaurantId: meta.restaurantId || null,
      restaurantName: meta.restaurantName || null,
      instructions: meta.instructions || null,
      cutleryOptIn: meta.cutleryOptIn === undefined ? null : meta.cutleryOptIn,
      deliveredAt: null,
      bill: meta.bill || null,
      billSummary: meta.billSummary || null,
      paymentMethod: 'upi',
      paymentStatus: 'paid',
      razorpayOrderId: null,
      razorpayPaymentId: String(details.mihpayid || details.bank_ref_num || cur.txnid),
      razorpaySignature: null,
      paymentVerifiedAt: nowIso(),
      smartChangeTxnId: null,
      deliveryAddressSnapshot: meta.deliveryAddressSnapshot || null,
    });
    if (created.error && created.code !== 409) return { error: created.error };
    order = created.order || (await orderStore.get(orderId));
    await cartStore.clear(cur.customer_id).catch(() => null);
  } else if (existing.paymentStatus !== 'paid') {
    // Defensive: mark paid fields if somehow exists.
    // (orderStore doesn't have generic updater for this; leave as-is if already paid path not possible)
  }
  const marked = await upiAttemptStore.markSuccessOnce(cur.txnid, {
    providerRef: String(details.mihpayid || details.bank_ref_num || ''),
    webhookEventId: source === 'webhook' ? String(details.mihpayid || cur.txnid) : (cur.webhook_event_id || null),
    verifiedAt: nowIso(),
  });
  // attach order_id in memory/DB if column exists; safe via update
  await upiAttemptStore.update(cur.txnid, { order_id: orderId, provider_ref: String(details.mihpayid || details.bank_ref_num || marked?.provider_ref || '') });

  // partner notification once (dedupe by checking existing in-memory? simple: only when not duplicate)
  if (!cur.notified && order) {
    try {
      await partnerNotificationStore.create({
        restaurantId: meta.restaurantId || null,
        orderId,
        customerId: cur.customer_id,
        kind: 'order_paid_upi',
        payload: { txnid: cur.txnid, amountPaise: cur.amount_paise, source },
      });
      await upiAttemptStore.update(cur.txnid, { notified: true });
    } catch (_) { /* notification failure must not break verified payment */ }
  }
  const finalAttempt = await upiAttemptStore.get(cur.txnid);
  return { attempt: finalAttempt, order, duplicate: Boolean(cur.status === 'success') };
}

const upiPaymentController = {
  create: async (req, res) => {
    try {
      const customerId = req.customerId || (req.body && req.body.customerId) || 'guest';
      if (!payu.isConfigured()) return res.status(503).json({ error: 'UPI payments are not configured', code: 'not_configured' });
      const body = req.body || {};
      const upiApp = clean(body.upiApp, 40) || null;
      const quote = await computeBillFromBody(body);
      if (quote.error) return res.status(400).json({ error: quote.error });
      if (!Number.isInteger(quote.amountPaise) || quote.amountPaise <= 0) return res.status(400).json({ error: 'Invalid payable amount' });

      const txnid = makeTxnId();
      const orderRef = clean(body.orderId, 64) || newOrderId();
      const existingOrder = await orderStore.get(orderRef);
      if (existingOrder) return res.status(409).json({ error: 'Order already exists' });

      const amountRupees = (quote.amountPaise / 100).toFixed(2);
      const base = publicBaseUrl(req);
      // surl/furl are browser redirects; app flow uses status polling.
      const surl = `${base}/checkout/upi/return?status=success&txnid=${encodeURIComponent(txnid)}`;
      const furl = `${base}/checkout/upi/return?status=failure&txnid=${encodeURIComponent(txnid)}`;
      const notifyurl = `${base}/checkout/upi/webhook`;

      const createRes = await payu.createUpiIntent({
        txnid,
        amountRupees,
        productinfo: clean(body.productinfo, 100) || `OXRO Order ${orderRef}`,
        firstname: clean(body.firstname, 60) || 'OXRO',
        email: clean(body.email, 120) || 'customer@oxro.in',
        phone: String(clean(body.phone, 20) || '9999999999').replace(/\D/g, '').slice(-10) || '9999999999',
        surl,
        furl,
        notifyurl,
        upiAppName: upiApp && upiApp !== 'any' ? upiApp : undefined,
        udf1: String(customerId).slice(0, 50),
        udf2: String(orderRef).slice(0, 50),
        udf3: String(quote.amountPaise).slice(0, 50),
      });

      const intentUriData = createRes.intentUriData || null;
      const attempt = await upiAttemptStore.create({
        txnid,
        customerId,
        orderRef,
        amountPaise: quote.amountPaise,
        upiApp,
        status: intentUriData ? 'initiated' : 'pending',
        intentUri: intentUriData,
        providerRef: createRes.referenceId || null,
        meta: {
          products: quote.products,
          distanceKm: quote.distanceKm,
          tipPaise: quote.tipPaise,
          discountPaise: quote.discountPaise,
          donationPaise: quote.donationPaise,
          billSummary: quote.billSummary,
          bill: quote.bill,
          restaurantId: quote.restaurantId,
          restaurantName: quote.restaurantName,
          instructions: quote.instructions,
          cutleryOptIn: quote.cutleryOptIn,
          deliveryAddressSnapshot: quote.deliveryAddressSnapshot,
          orderRef,
        },
      });

      if (!intentUriData) {
        // still return attempt; client can poll / treat as pending
        return res.status(502).json({ error: 'Could not start UPI payment', code: 'intent_unavailable', txnid, attemptId: txnid });
      }
      return res.status(201).json({
        txnid,
        orderRef,
        amountPaise: quote.amountPaise,
        currency: 'INR',
        intentUriData,
        provider: 'payu',
        status: attempt.status,
      });
    } catch (err) {
      if (err && (err.code === 'not_configured' || err.code === 'unreachable')) {
        return res.status(503).json({ error: err.message, code: err.code });
      }
      console.error('[upi.create]', err);
      return res.status(500).json({ error: 'Could not create UPI payment' });
    }
  },

  status: async (req, res) => {
    try {
      const customerId = req.customerId || null;
      const txnid = String(req.params.txnid || '').trim();
      if (!txnid) return res.status(400).json({ error: 'txnid is required' });
      const attempt = await upiAttemptStore.get(txnid);
      if (!attempt) return res.status(404).json({ error: 'Payment attempt not found' });
      if (customerId && String(attempt.customer_id) !== String(customerId)) {
        return res.status(404).json({ error: 'Payment attempt not found' });
      }
      // terminal states
      if (['success', 'failed', 'cancelled'].includes(attempt.status)) {
        const order = attempt.order_id ? await orderStore.get(attempt.order_id) : null;
        return res.json({ txnid, status: attempt.status, orderId: attempt.order_id || order?.id || null, amountPaise: attempt.amount_paise, providerRef: attempt.provider_ref || null, order });
      }

      // ask PayU (authoritative)
      let verification;
      try {
        verification = await payu.verifyTransaction(txnid);
      } catch (err) {
        // network/config issue: keep pending
        return res.json({ txnid, status: attempt.status || 'pending', orderId: attempt.order_id || null, amountPaise: attempt.amount_paise, verifyError: err.code || 'verify_unreachable' });
      }

      if (verification.status === 'success') {
        const details = verification.details || {};
        const fin = await finalizeVerifiedSuccess({ ...attempt, txnid }, details, 'status_poll');
        if (fin.error) {
          const latest = await upiAttemptStore.get(txnid);
          return res.json({ txnid, status: latest?.status || 'verification_required', orderId: latest?.order_id || null, amountPaise: attempt.amount_paise, error: fin.error });
        }
        return res.json({ txnid, status: 'success', orderId: fin.order?.id || fin.attempt?.order_id || attempt.order_ref, amountPaise: attempt.amount_paise, order: fin.order || null });
      }
      if (verification.status === 'failure') {
        await upiAttemptStore.markFailed(txnid, 'payment_failed');
        return res.json({ txnid, status: 'failed', orderId: attempt.order_id || null, amountPaise: attempt.amount_paise });
      }
      // pending / not_found / error => keep pending (no auto-fail)
      if (attempt.status === 'initiated') await upiAttemptStore.markPending(txnid);
      const latest = await upiAttemptStore.get(txnid);
      return res.json({ txnid, status: latest?.status || 'pending', orderId: latest?.order_id || null, amountPaise: attempt.amount_paise });
    } catch (err) {
      console.error('[upi.status]', err);
      return res.status(500).json({ error: 'Could not fetch UPI payment status' });
    }
  },

  webhook: async (req, res) => {
    try {
      const raw = Buffer.isBuffer(req.body) ? req.body.toString('utf8') : (typeof req.body === 'string' ? req.body : '');
      // PayU sends form-encoded by default; also accept JSON.
      let payload = {};
      const ct = String(req.headers['content-type'] || '');
      if (ct.includes('application/json')) {
        payload = JSON.parse(raw || '{}');
      } else {
        const params = new URLSearchParams(raw);
        for (const [k, v] of params.entries()) payload[k] = v;
        // if body parser already parsed as object (non-raw route), merge
        if (!raw && req.body && typeof req.body === 'object' && !Buffer.isBuffer(req.body)) payload = req.body;
      }
      const txnid = String(payload.txnid || payload.txnId || '').trim();
      if (!txnid) return res.status(400).json({ error: 'txnid missing' });
      const attempt = await upiAttemptStore.get(txnid);
      if (!attempt) return res.status(200).json({ ok: true, ignored: true }); // don't leak

      // hash check (if present). If missing/invalid, do not trust payload; do status fetch.
      const hashCheck = payu.reverseHashValid(payload);
      let trustedDetails = null;
      if (hashCheck.present && hashCheck.valid) {
        trustedDetails = payload;
      } else {
        // ignore payload values; fetch authoritative state
        try {
          const verification = await payu.verifyTransaction(txnid);
          if (verification.status === 'success') trustedDetails = verification.details || {};
          else if (verification.status === 'failure') {
            await upiAttemptStore.markFailed(txnid, 'payment_failed');
            return res.status(200).json({ ok: true });
          } else {
            await upiAttemptStore.markPending(txnid);
            return res.status(200).json({ ok: true, pending: true });
          }
        } catch (_) {
          return res.status(200).json({ ok: true, pending: true });
        }
      }

      const status = String((trustedDetails.status || payload.status || '')).toLowerCase();
      if (status === 'success') {
        // also cross-check via verify API before finalizing when source is webhook payload
        let details = trustedDetails;
        try {
          const verification = await payu.verifyTransaction(txnid);
          if (verification.status === 'success' && verification.details) details = verification.details;
          else if (verification.status !== 'success') {
            // conflicting state: don't confirm
            await upiAttemptStore.markPending(txnid);
            return res.status(200).json({ ok: true, pending: true });
          }
        } catch (_) {
          // cannot cross-verify now; keep pending (strict)
          await upiAttemptStore.update(txnid, { status: 'verification_required' });
          return res.status(200).json({ ok: true, verification_required: true });
        }
        const fin = await finalizeVerifiedSuccess({ ...attempt, txnid }, details, 'webhook');
        if (fin.error) return res.status(200).json({ ok: true, error: fin.error });
        return res.status(200).json({ ok: true, status: 'success' });
      }
      if (status === 'failure' || status === 'failed') {
        await upiAttemptStore.markFailed(txnid, 'payment_failed');
        return res.status(200).json({ ok: true, status: 'failed' });
      }
      await upiAttemptStore.markPending(txnid);
      return res.status(200).json({ ok: true, status: 'pending' });
    } catch (err) {
      console.error('[upi.webhook]', err);
      // return 200 to avoid noisy retries but do not confirm payment
      return res.status(200).json({ ok: false });
    }
  },

  // browser return landing (optional)
  returnPage: async (req, res) => {
    const status = String(req.query.status || 'pending');
    res.status(200).send(`<!doctype html><html><body><h3>OXRO payment ${status}</h3><p>You can return to the app. Do not close if payment is still processing.</p></body></html>`);
  },
};

module.exports = upiPaymentController;
