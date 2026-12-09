'use strict';

const { getSupabase, ensureCustomer } = require('../db/helpers');

const mem = new Map();

function key(txnid) { return String(txnid || ''); }

async function create(row) {
  const now = new Date().toISOString();
  const rec = {
    txnid: String(row.txnid),
    customer_id: String(row.customerId),
    order_ref: row.orderRef ? String(row.orderRef) : null,
    amount_paise: Math.round(Number(row.amountPaise)),
    currency: 'INR',
    upi_app: row.upiApp ? String(row.upiApp) : null,
    status: row.status || 'created',
    intent_uri: row.intentUri || null,
    provider_ref: row.providerRef || null,
    error_code: row.errorCode || null,
    webhook_event_id: null,
    verified_at: null,
    meta: row.meta || null,
    created_at: now,
    updated_at: now,
  };
  const sb = getSupabase();
  if (!sb) { mem.set(key(rec.txnid), rec); return rec; }
  await ensureCustomer(rec.customer_id);
  const { data, error } = await sb.from('upi_payment_attempts').upsert(rec, { onConflict: 'txnid' }).select('*').single();
  if (error) { mem.set(key(rec.txnid), rec); return rec; }
  return data;
}

async function get(txnid) {
  const k = key(txnid);
  const sb = getSupabase();
  if (!sb) return mem.get(k) || null;
  const { data, error } = await sb.from('upi_payment_attempts').select('*').eq('txnid', k).maybeSingle();
  if (error) return mem.get(k) || null;
  return data || null;
}

function canTransition(cur, next) {
  if (cur === next) return true;
  const allowed = {
    created: new Set(['initiated', 'pending', 'success', 'failed', 'cancelled', 'verification_required']),
    initiated: new Set(['pending', 'success', 'failed', 'cancelled', 'verification_required']),
    pending: new Set(['success', 'failed', 'cancelled', 'verification_required']),
    verification_required: new Set(['success', 'failed', 'cancelled']),
    success: new Set(['success']),
    failed: new Set(['failed']),
    cancelled: new Set(['cancelled']),
  };
  return Boolean(allowed[cur] && allowed[cur].has(next));
}

async function update(txnid, patch = {}) {
  const k = key(txnid);
  const now = new Date().toISOString();
  const sb = getSupabase();
  if (!sb) {
    const cur = mem.get(k);
    if (!cur) return null;
    if (patch.status && !canTransition(cur.status, patch.status)) return cur;
    const next = { ...cur, ...patch, updated_at: now };
    mem.set(k, next);
    return next;
  }
  const cur = await get(k);
  if (!cur) return null;
  if (patch.status && !canTransition(cur.status, patch.status)) return cur;
  const row = { ...patch, updated_at: now };
  const { data, error } = await sb.from('upi_payment_attempts').update(row).eq('txnid', k).select('*').maybeSingle();
  if (error) return cur;
  return data || cur;
}

async function markInitiated(txnid, { intentUri, providerRef } = {}) {
  return update(txnid, { status: 'initiated', intent_uri: intentUri || null, provider_ref: providerRef || null });
}
async function markPending(txnid) { return update(txnid, { status: 'pending' }); }
async function markCancelled(txnid) { return update(txnid, { status: 'cancelled' }); }
async function markFailed(txnid, errorCode) { return update(txnid, { status: 'failed', error_code: errorCode || 'failed' }); }

async function markSuccessOnce(txnid, { providerRef, webhookEventId, verifiedAt } = {}) {
  const cur = await get(txnid);
  if (!cur) return null;
  // idempotent: once success, keep success
  if (cur.status === 'success') return cur;
  return update(txnid, {
    status: 'success',
    provider_ref: providerRef || cur.provider_ref || null,
    webhook_event_id: webhookEventId || cur.webhook_event_id || null,
    verified_at: verifiedAt || cur.verified_at || new Date().toISOString(),
  });
}

function resetForTests() { mem.clear(); }

module.exports = { create, get, update, markInitiated, markPending, markCancelled, markFailed, markSuccessOnce, resetForTests };
