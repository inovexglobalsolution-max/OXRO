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

async function listByRestaurants(restaurantIds, { limit = 50 } = {}) {
  const ids = [...new Set((restaurantIds || []).map((id) => String(id || '')).filter(Boolean))];
  if (!ids.length) return [];
  const sb = getSupabase();
  if (!sb) {
    return mem.filter((r) => ids.includes(String(r.restaurant_id || '')))
      .sort((a, b) => String(b.created_at).localeCompare(String(a.created_at))).slice(0, limit);
  }
  const { data, error } = await sb.from('partner_notifications').select('*').in('restaurant_id', ids).order('created_at', { ascending: false }).limit(limit);
  if (error) {
    return mem.filter((r) => ids.includes(String(r.restaurant_id || '')))
      .sort((a, b) => String(b.created_at).localeCompare(String(a.created_at))).slice(0, limit);
  }
  return data || [];
}

async function getById(id) {
  const needle = String(id || '');
  const sb = getSupabase();
  if (!sb) return mem.find((r) => r.id === needle) || null;
  const { data, error } = await sb.from('partner_notifications').select('*').eq('id', needle).maybeSingle();
  if (error) return mem.find((r) => r.id === needle) || null;
  return data || null;
}

async function markRead(id, restaurantIds) {
  const ids = [...new Set((restaurantIds || []).map((v) => String(v || '')).filter(Boolean))];
  const row = await getById(id);
  if (!row || !ids.includes(String(row.restaurant_id || ''))) return null;
  if (row.read_at) return row;
  const readAt = nowIso();
  const sb = getSupabase();
  if (!sb) {
    const i = mem.findIndex((r) => r.id === row.id);
    if (i >= 0) mem[i] = { ...mem[i], read_at: readAt };
    return mem[i] || { ...row, read_at: readAt };
  }
  const { data, error } = await sb.from('partner_notifications').update({ read_at: readAt }).eq('id', row.id).in('restaurant_id', ids).select('*').single();
  if (error) {
    const i = mem.findIndex((r) => r.id === row.id);
    if (i >= 0) mem[i] = { ...mem[i], read_at: readAt };
    return mem[i] || { ...row, read_at: readAt };
  }
  return data;
}

async function markAllRead(restaurantIds) {
  const ids = [...new Set((restaurantIds || []).map((v) => String(v || '')).filter(Boolean))];
  if (!ids.length) return 0;
  const readAt = nowIso();
  const sb = getSupabase();
  if (!sb) {
    let n = 0;
    for (let i = 0; i < mem.length; i++) {
      if (ids.includes(String(mem[i].restaurant_id || '')) && !mem[i].read_at) {
        mem[i] = { ...mem[i], read_at: readAt };
        n++;
      }
    }
    return n;
  }
  const { data, error } = await sb.from('partner_notifications').update({ read_at: readAt }).in('restaurant_id', ids).is('read_at', null).select('id');
  if (error) return 0;
  return Array.isArray(data) ? data.length : 0;
}

function resetForTests() { mem.length = 0; }

module.exports = { create, listByRestaurant, listByRestaurants, getById, markRead, markAllRead, resetForTests };
