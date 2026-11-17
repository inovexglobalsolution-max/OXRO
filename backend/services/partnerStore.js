'use strict';

const { nowIso, newId } = require('../utils/ids');
const { getSupabase, dbError } = require('../db/helpers');

const partners = new Map(); // in-memory fallback (tests / no credentials)

const COLUMNS =
  'id, name, email, restaurant_name, phone, city, email_verified_at, status, created_at, updated_at';

function fromRow(r) {
  if (!r) return null;
  return {
    id: r.id,
    name: r.name || '',
    email: r.email || '',
    restaurantName: r.restaurant_name || '',
    phone: r.phone || '',
    city: r.city || '',
    emailVerifiedAt: r.email_verified_at || null,
    status: r.status || 'active',
    createdAt: r.created_at,
    updatedAt: r.updated_at,
  };
}

function fromMemory(p) {
  if (!p) return null;
  return { ...p };
}

function publicPartner(p) {
  if (!p) return null;
  return {
    id: p.id,
    name: p.name,
    email: p.email,
    restaurantName: p.restaurantName,
    phone: p.phone,
    city: p.city,
    emailVerified: !!p.emailVerifiedAt,
  };
}

function normalizeEmail(email) {
  return String(email || '').trim().toLowerCase();
}

async function getByEmail(email) {
  const normalized = normalizeEmail(email);
  const sb = getSupabase();
  if (!sb) {
    const found = [...partners.values()].find((p) => p.email === normalized);
    return fromMemory(found);
  }
  const { data, error } = await sb
    .from('partner_users')
    .select(COLUMNS)
    .eq('email', normalized)
    .maybeSingle();
  if (error) throw dbError(error, 'partner.getByEmail');
  return fromRow(data);
}

async function getById(id) {
  const sb = getSupabase();
  if (!sb) return fromMemory(partners.get(id));
  const { data, error } = await sb
    .from('partner_users')
    .select(COLUMNS)
    .eq('id', id)
    .maybeSingle();
  if (error) throw dbError(error, 'partner.getById');
  return fromRow(data);
}

async function create({ name, email, restaurantName, phone, city }) {
  const normalized = normalizeEmail(email);
  const sb = getSupabase();
  if (!sb) {
    const now = nowIso();
    const partner = {
      id: newId('ptr'),
      name: String(name || '').trim(),
      email: normalized,
      restaurantName: String(restaurantName || '').trim(),
      phone: String(phone || '').trim(),
      city: String(city || '').trim(),
      emailVerifiedAt: null,
      status: 'active',
      createdAt: now,
      updatedAt: now,
    };
    partners.set(partner.id, partner);
    return { ...partner };
  }
  const patch = {
    name: String(name || '').trim(),
    email: normalized,
    restaurant_name: String(restaurantName || '').trim(),
    phone: String(phone || '').trim(),
    city: String(city || '').trim(),
    updated_at: nowIso(),
  };
  const { data, error } = await sb
    .from('partner_users')
    .insert(patch)
    .select(COLUMNS)
    .single();
  if (error) throw dbError(error, 'partner.create');
  return fromRow(data);
}

async function markVerified(email) {
  const normalized = normalizeEmail(email);
  const now = nowIso();
  const sb = getSupabase();
  if (!sb) {
    const found = [...partners.values()].find((p) => p.email === normalized);
    if (!found) return null;
    found.emailVerifiedAt = found.emailVerifiedAt || now;
    found.updatedAt = now;
    partners.set(found.id, found);
    return { ...found };
  }
  const { data, error } = await sb
    .from('partner_users')
    .update({ email_verified_at: now, updated_at: now })
    .eq('email', normalized)
    .select(COLUMNS)
    .maybeSingle();
  if (error) throw dbError(error, 'partner.markVerified');
  return fromRow(data);
}

function resetForTests() {
  partners.clear();
}

module.exports = {
  getByEmail,
  getById,
  create,
  markVerified,
  publicPartner,
  resetForTests,
};
