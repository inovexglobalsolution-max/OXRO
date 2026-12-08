'use strict';

const { getSupabase, ensureCustomer } = require('../db/helpers');

const mem = new Map();

function rowKey(id) { return String(id || ''); }

async function create({ razorpayOrderId, customerId, orderId, amountPaise }) {
  const now = new Date().toISOString();
  const row = {
    razorpay_order_id: String(razorpayOrderId),
    customer_id: String(customerId),
    order_id: orderId ? String(orderId) : null,
    amount_paise: Math.round(Number(amountPaise)),
    status: 'created',
    razorpay_payment_id: null,
    razorpay_signature: null,
    created_at: now,
    updated_at: now,
    verified_at: null,
  };
  const sb = getSupabase();
  if (!sb) { mem.set(rowKey(row.razorpay_order_id), row); return row; }
  await ensureCustomer(customerId);
  const { data, error } = await sb.from('payment_attempts').upsert(row, { onConflict: 'razorpay_order_id' }).select('*').single();
  if (error) { mem.set(rowKey(row.razorpay_order_id), row); return row; }
  return data;
}

async function get(razorpayOrderId) {
  const key = rowKey(razorpayOrderId);
  const sb = getSupabase();
  if (!sb) return mem.get(key) || null;
  const { data, error } = await sb.from('payment_attempts').select('*').eq('razorpay_order_id', key).maybeSingle();
  if (error) return mem.get(key) || null;
  return data || null;
}

async function markVerified({ razorpayOrderId, customerId, razorpayPaymentId, razorpaySignature }) {
  const key = rowKey(razorpayOrderId);
  const now = new Date().toISOString();
  const sb = getSupabase();
  if (!sb) {
    const cur = mem.get(key);
    if (!cur || String(cur.customer_id) !== String(customerId)) return null;
    if (cur.razorpay_payment_id && cur.razorpay_payment_id !== razorpayPaymentId) return null;
    const next = { ...cur, status: cur.status === 'consumed' ? 'consumed' : 'verified', razorpay_payment_id: razorpayPaymentId, razorpay_signature: razorpaySignature, verified_at: cur.verified_at || now, updated_at: now };
    mem.set(key, next); return next;
  }
  await ensureCustomer(customerId);
  const cur = await get(key);
  if (!cur || String(cur.customer_id) !== String(customerId)) return null;
  if (cur.razorpay_payment_id && cur.razorpay_payment_id !== razorpayPaymentId) return null;
  const status = cur.status === 'consumed' ? 'consumed' : 'verified';
  const { data, error } = await sb.from('payment_attempts').update({ status, razorpay_payment_id: razorpayPaymentId, razorpay_signature: razorpaySignature || cur.razorpay_signature, verified_at: cur.verified_at || now, updated_at: now }).eq('razorpay_order_id', key).eq('customer_id', String(customerId)).select('*').maybeSingle();
  if (error) return null;
  return data || null;
}

async function markConsumed({ razorpayOrderId, razorpayPaymentId, customerId }) {
  const key = rowKey(razorpayOrderId);
  const now = new Date().toISOString();
  const sb = getSupabase();
  if (!sb) {
    const cur = mem.get(key);
    if (!cur || String(cur.customer_id) !== String(customerId)) return null;
    if (cur.status !== 'verified' || cur.razorpay_payment_id !== razorpayPaymentId) return null;
    const next = { ...cur, status: 'consumed', updated_at: now };
    mem.set(key, next); return next;
  }
  const { data, error } = await sb.from('payment_attempts').update({ status: 'consumed', updated_at: now }).eq('razorpay_order_id', key).eq('customer_id', String(customerId)).eq('status', 'verified').eq('razorpay_payment_id', razorpayPaymentId).select('*').maybeSingle();
  if (error) return null;
  return data || null;
}

async function markFailed({ razorpayOrderId }) {
  const key = rowKey(razorpayOrderId);
  const now = new Date().toISOString();
  const sb = getSupabase();
  if (!sb) { const cur = mem.get(key); if (!cur) return null; const next = { ...cur, status: 'failed', updated_at: now }; mem.set(key,next); return next; }
  const { data } = await sb.from('payment_attempts').update({ status: 'failed', updated_at: now }).eq('razorpay_order_id', key).neq('status', 'consumed').select('*').maybeSingle();
  return data || null;
}

function resetForTests() { mem.clear(); }

module.exports = { create, get, markVerified, markConsumed, markFailed, resetForTests };