'use strict';

const { getSupabase, ensureCustomer } = require('../db/helpers');
const { newId, nowIso } = require('../utils/ids');

const mem = [];

async function create({ restaurantId, orderId, customerId, kind = 'order_paid', payload = null }) {
  const row = {
    id: newId('pn'),
    restaurant_id: restaurantId ? String(restaurantId) : null,
    order_id: String(orderId),
    customer_id: String(customerId),
    kind,
    payload,
    read_at: null,
    created_at: nowIso(),
  };
  const sb = getSupabase();
  if (!sb) { mem.unshift(row); return row; }
  await ensureCustomer(customerId);
  const { data, error } = await sb.from('partner_notifications').insert(row).select('*').single();
  if (error) { mem.unshift(row); return row; }
  return data;
}

async function listByRestaurant(restaurantId, { limit = 50 } = {}) {
  const rid = String(restaurantId || '');
  const sb = getSupabase();
  if (!sb) return mem.filter((r) => String(r.restaurant_id) === rid).slice(0, limit);
  const { data, error } = await sb.from('partner_notifications').select('*').eq('restaurant_id', rid).order('created_at', { ascending: false }).limit(limit);
  if (error) return mem.filter((r) => String(r.restaurant_id) === rid).slice(0, limit);
  return data || [];
}

function resetForTests() { mem.length = 0; }

module.exports = { create, listByRestaurant, resetForTests };
