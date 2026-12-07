'use strict';

const { getSupabase, dbError, ensureCustomer } = require('../db/helpers');

const mem = new Map(); // customerId -> { customer_id, razorpay_customer_id }

function view(row) {
  return {
    customerId: row.customer_id,
    razorpayCustomerId: row.razorpay_customer_id,
  };
}

async function get(customerId) {
  const sb = getSupabase();
  if (!sb) return mem.get(customerId) ? view(mem.get(customerId)) : null;
  await ensureCustomer(customerId);
  const { data, error } = await sb
    .from('razorpay_customers')
    .select('customer_id,razorpay_customer_id')
    .eq('customer_id', customerId)
    .maybeSingle();
  if (error) throw dbError(error, 'razorpay_customers.get');
  return data ? view(data) : null;
}

async function put(customerId, razorpayCustomerId) {
  const now = new Date().toISOString();
  const row = {
    customer_id: customerId,
    razorpay_customer_id: String(razorpayCustomerId),
    updated_at: now,
  };
  const sb = getSupabase();
  if (!sb) {
    const existing = mem.get(customerId) || { created_at: now };
    const next = { ...existing, ...row };
    mem.set(customerId, next);
    return view(next);
  }
  await ensureCustomer(customerId);
  const { data, error } = await sb
    .from('razorpay_customers')
    .upsert({ ...row, created_at: now }, { onConflict: 'customer_id' })
    .select('customer_id,razorpay_customer_id')
    .single();
  if (error) throw dbError(error, 'razorpay_customers.put');
  return view(data);
}

module.exports = { get, put };
