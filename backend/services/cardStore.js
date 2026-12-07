'use strict';

const { randomUUID } = require('crypto');
const { getSupabase, dbError, ensureCustomer } = require('../db/helpers');

const books = new Map(); // in-memory fallback: customerId -> Map(id,row)

function book(customerId) {
  let b = books.get(customerId);
  if (!b) {
    b = new Map();
    books.set(customerId, b);
  }
  return b;
}

function isDebit(cardType) {
  const v = String(cardType || '').toLowerCase();
  return v.includes('debit');
}

function normalizeCardType(cardType) {
  return isDebit(cardType) ? 'debit_card' : 'credit_card';
}

function legacyCardType(cardType) {
  return isDebit(cardType) ? 'Debit Card' : 'Credit Card';
}

function normalizeBrand(brand) {
  const v = String(brand || 'unknown').toLowerCase().trim();
  if (['visa', 'mastercard', 'rupay', 'amex', 'discover', 'unknown'].includes(v)) return v;
  return v || 'unknown';
}

function digitsOnly(value) {
  return String(value || '').replace(/\D/g, '');
}

function normalizeMonth(v) {
  const n = Number(v);
  if (Number.isInteger(n) && n >= 1 && n <= 12) return n;
  return 1;
}

function normalizeYear(v) {
  const raw = digitsOnly(v);
  let n = Number(raw);
  if (!Number.isInteger(n)) return 2030;
  if (raw.length === 2) n = 2000 + n;
  if (n < 2024 || n > 2099) return 2030;
  return n;
}

function view(row) {
  const type = row.card_type || row.cardType || 'credit_card';
  const last4 = String(row.card_last_four || row.last4 || '').slice(-4);
  const brand = normalizeBrand(row.card_brand || row.network || row.brand);
  return {
    id: row.id,
    userId: row.user_id || row.userId || null,
    cardType: legacyCardType(type),
    type,
    cardHolderName: row.card_holder_name || row.cardHolderName || '',
    cardLastFour: last4,
    last4,
    cardBrand: brand,
    brand,
    network: brand,
    expiryMonth: normalizeMonth(row.expiry_month ?? row.expiryMonth),
    expiryYear: normalizeYear(row.expiry_year ?? row.expiryYear),
    paymentToken: row.payment_token || row.paymentToken || row.token_id || row.tokenId || null,
    tokenId: row.payment_token || row.paymentToken || row.token_id || row.tokenId || null,
    isDefault: !!(row.is_default ?? row.isDefault),
    createdAt: row.created_at || row.createdAt || null,
    updatedAt: row.updated_at || row.updatedAt || null,
    maskedNumber: `•••• ${last4}`,
  };
}

function sortByCreatedDesc(rows) {
  return [...rows].sort((a, b) => {
    const da = Date.parse(a.created_at || a.createdAt || 0) || 0;
    const db = Date.parse(b.created_at || b.createdAt || 0) || 0;
    return db - da;
  });
}

function idKey(id) {
  return String(id || '').trim();
}

async function list(customerId) {
  const sb = getSupabase();
  if (!sb) {
    return { cards: sortByCreatedDesc([...book(customerId).values()]).map(view) };
  }
  await ensureCustomer(customerId);
  const { data, error } = await sb
    .from('payment_methods')
    .select('id,user_id,card_type,card_holder_name,card_last_four,card_brand,expiry_month,expiry_year,payment_token,is_default,created_at,updated_at')
    .eq('user_id', customerId)
    .order('created_at', { ascending: false });
  if (error) throw dbError(error, 'cards.list');
  return { cards: (data || []).map(view) };
}

async function save(customerId, card) {
  const now = new Date().toISOString();
  const wantsDefault = !!card.isDefault;
  const row = {
    id: randomUUID(),
    user_id: customerId,
    card_type: normalizeCardType(card.cardType),
    card_holder_name: String(card.holderName || card.cardHolderName || '').trim(),
    card_last_four: String(card.last4 || card.cardLastFour || '').slice(-4),
    card_brand: normalizeBrand(card.brand || card.network),
    expiry_month: normalizeMonth(card.expiryMonth),
    expiry_year: normalizeYear(card.expiryYear),
    payment_token: String(card.tokenId || card.paymentToken || card.token || '').trim(),
    is_default: wantsDefault,
    created_at: now,
    updated_at: now,
  };
  const sb = getSupabase();
  if (!sb) {
    const b = book(customerId);
    if (wantsDefault) {
      for (const [k, v] of b.entries()) b.set(k, { ...v, is_default: false, updated_at: now });
    } else if (![...b.values()].some((v) => v.is_default)) {
      row.is_default = true;
    }
    b.set(row.id, row);
    return { card: view(row) };
  }
  await ensureCustomer(customerId);
  if (wantsDefault) {
    const { error: clearErr } = await sb
      .from('payment_methods')
      .update({ is_default: false, updated_at: now })
      .eq('user_id', customerId)
      .eq('is_default', true);
    if (clearErr) throw dbError(clearErr, 'cards.clearDefault');
  } else {
    const { data: existing, error: exErr } = await sb
      .from('payment_methods')
      .select('id')
      .eq('user_id', customerId)
      .eq('is_default', true)
      .limit(1);
    if (exErr) throw dbError(exErr, 'cards.defaultLookup');
    if (!existing || existing.length === 0) row.is_default = true;
  }
  const { data, error } = await sb
    .from('payment_methods')
    .insert(row)
    .select('id,user_id,card_type,card_holder_name,card_last_four,card_brand,expiry_month,expiry_year,payment_token,is_default,created_at,updated_at')
    .single();
  if (error) throw dbError(error, 'cards.save');
  return { card: view(data) };
}

async function update(customerId, cardId, patch) {
  const id = idKey(cardId);
  const now = new Date().toISOString();
  const updates = { updated_at: now };
  if (patch.holderName !== undefined || patch.cardHolderName !== undefined) {
    updates.card_holder_name = String(patch.holderName ?? patch.cardHolderName ?? '').trim();
  }
  if (patch.expiryMonth !== undefined) updates.expiry_month = normalizeMonth(patch.expiryMonth);
  if (patch.expiryYear !== undefined) updates.expiry_year = normalizeYear(patch.expiryYear);
  if (patch.brand !== undefined || patch.cardBrand !== undefined || patch.network !== undefined) {
    updates.card_brand = normalizeBrand(patch.brand ?? patch.cardBrand ?? patch.network);
  }
  if (patch.cardType !== undefined || patch.type !== undefined) {
    updates.card_type = normalizeCardType(patch.cardType ?? patch.type);
  }
  const sb = getSupabase();
  if (!sb) {
    const b = book(customerId);
    const cur = b.get(id);
    if (!cur) return { error: 'Card not found', code: 404 };
    const next = { ...cur, ...updates };
    b.set(id, next);
    return { card: view(next) };
  }
  await ensureCustomer(customerId);
  const { data, error } = await sb
    .from('payment_methods')
    .update(updates)
    .eq('id', id)
    .eq('user_id', customerId)
    .select('id,user_id,card_type,card_holder_name,card_last_four,card_brand,expiry_month,expiry_year,payment_token,is_default,created_at,updated_at')
    .maybeSingle();
  if (error) throw dbError(error, 'cards.update');
  if (!data) return { error: 'Card not found', code: 404 };
  return { card: view(data) };
}

async function setDefault(customerId, cardId) {
  const id = idKey(cardId);
  const now = new Date().toISOString();
  const sb = getSupabase();
  if (!sb) {
    const b = book(customerId);
    if (!b.has(id)) return { error: 'Card not found', code: 404 };
    for (const [k, v] of b.entries()) b.set(k, { ...v, is_default: k === id, updated_at: now });
    return { card: view(b.get(id)) };
  }
  await ensureCustomer(customerId);
  const { data: existing, error: findErr } = await sb
    .from('payment_methods')
    .select('id')
    .eq('id', id)
    .eq('user_id', customerId)
    .maybeSingle();
  if (findErr) throw dbError(findErr, 'cards.find');
  if (!existing) return { error: 'Card not found', code: 404 };
  const { error: clearErr } = await sb
    .from('payment_methods')
    .update({ is_default: false, updated_at: now })
    .eq('user_id', customerId)
    .eq('is_default', true);
  if (clearErr) throw dbError(clearErr, 'cards.clearDefault');
  const { data, error } = await sb
    .from('payment_methods')
    .update({ is_default: true, updated_at: now })
    .eq('id', id)
    .eq('user_id', customerId)
    .select('id,user_id,card_type,card_holder_name,card_last_four,card_brand,expiry_month,expiry_year,payment_token,is_default,created_at,updated_at')
    .single();
  if (error) throw dbError(error, 'cards.setDefault');
  return { card: view(data) };
}

async function getById(customerId, cardId) {
  const id = idKey(cardId);
  const sb = getSupabase();
  if (!sb) {
    const cur = book(customerId).get(id);
    return cur ? { card: view(cur) } : { error: 'Card not found', code: 404 };
  }
  await ensureCustomer(customerId);
  const { data, error } = await sb
    .from('payment_methods')
    .select('id,user_id,card_type,card_holder_name,card_last_four,card_brand,expiry_month,expiry_year,payment_token,is_default,created_at,updated_at')
    .eq('id', id)
    .eq('user_id', customerId)
    .maybeSingle();
  if (error) throw dbError(error, 'cards.get');
  if (!data) return { error: 'Card not found', code: 404 };
  return { card: view(data) };
}

async function saveTokenCard(customerId, card) {
  // Upserts a Razorpay-sourced token card (no PAN/CVV). tokenId is the Razorpay token id.
  const token = String(card.tokenId || card.paymentToken || '').trim();
  if (!token) return { error: 'Card token is required', code: 400 };
  const now = new Date().toISOString();
  const wantsDefault = !!card.isDefault;
  const sb = getSupabase();
  if (!sb) {
    const b = book(customerId);
    const existing = [...b.values()].find((v) => String(v.payment_token) === token);
    const row = {
      id: (existing && existing.id) || randomUUID(),
      user_id: customerId,
      card_type: normalizeCardType(card.cardType),
      card_holder_name: String(card.holderName || card.cardHolderName || '').trim(),
      card_last_four: String(card.last4 || card.cardLastFour || '').slice(-4),
      card_brand: normalizeBrand(card.brand || card.network),
      expiry_month: normalizeMonth(card.expiryMonth),
      expiry_year: normalizeYear(card.expiryYear),
      payment_token: token,
      is_default: wantsDefault || !!(existing && existing.is_default),
      created_at: (existing && existing.created_at) || now,
      updated_at: now,
    };
    if (wantsDefault) {
      for (const [k, v] of b.entries()) b.set(k, { ...v, is_default: false, updated_at: now });
      row.is_default = true;
    } else if (!row.is_default && ![...b.values()].some((v) => v.is_default)) {
      row.is_default = true;
    }
    b.set(row.id, row);
    return { card: view(row) };
  }
  await ensureCustomer(customerId);
  const { data: found, error: findErr } = await sb
    .from('payment_methods')
    .select('id,is_default')
    .eq('user_id', customerId)
    .eq('payment_token', token)
    .maybeSingle();
  if (findErr) throw dbError(findErr, 'cards.findToken');
  const row = {
    user_id: customerId,
    card_type: normalizeCardType(card.cardType),
    card_holder_name: String(card.holderName || card.cardHolderName || '').trim(),
    card_last_four: String(card.last4 || card.cardLastFour || '').slice(-4),
    card_brand: normalizeBrand(card.brand || card.network),
    expiry_month: normalizeMonth(card.expiryMonth),
    expiry_year: normalizeYear(card.expiryYear),
    payment_token: token,
    updated_at: now,
  };
  if (wantsDefault) {
    const { error: clearErr } = await sb
      .from('payment_methods')
      .update({ is_default: false, updated_at: now })
      .eq('user_id', customerId)
      .eq('is_default', true);
    if (clearErr) throw dbError(clearErr, 'cards.clearDefault');
    row.is_default = true;
  } else if (found) {
    row.is_default = !!found.is_default;
  } else {
    const { data: existing, error: exErr } = await sb
      .from('payment_methods')
      .select('id')
      .eq('user_id', customerId)
      .eq('is_default', true)
      .limit(1);
    if (exErr) throw dbError(exErr, 'cards.defaultLookup');
    row.is_default = !(existing && existing.length);
  }
  if (found) {
    const { data, error } = await sb
      .from('payment_methods')
      .update(row)
      .eq('id', found.id)
      .eq('user_id', customerId)
      .select('id,user_id,card_type,card_holder_name,card_last_four,card_brand,expiry_month,expiry_year,payment_token,is_default,created_at,updated_at')
      .single();
    if (error) throw dbError(error, 'cards.updateToken');
    return { card: view(data) };
  }
  const insert = { id: randomUUID(), created_at: now, ...row };
  const { data, error } = await sb
    .from('payment_methods')
    .insert(insert)
    .select('id,user_id,card_type,card_holder_name,card_last_four,card_brand,expiry_month,expiry_year,payment_token,is_default,created_at,updated_at')
    .single();
  if (error) throw dbError(error, 'cards.saveToken');
  return { card: view(data) };
}

async function remove(customerId, cardId) {
  const id = idKey(cardId);
  const sb = getSupabase();
  if (!sb) {
    const b = book(customerId);
    const cur = b.get(id);
    if (!cur) return { error: 'Card not found', code: 404 };
    b.delete(id);
    if (cur.is_default) {
      const next = sortByCreatedDesc([...b.values()])[0];
      if (next) b.set(next.id, { ...next, is_default: true, updated_at: new Date().toISOString() });
    }
    return { ok: true };
  }
  await ensureCustomer(customerId);
  const { data: cur, error: findErr } = await sb
    .from('payment_methods')
    .select('id,is_default')
    .eq('id', id)
    .eq('user_id', customerId)
    .maybeSingle();
  if (findErr) throw dbError(findErr, 'cards.find');
  if (!cur) return { error: 'Card not found', code: 404 };
  const { error } = await sb
    .from('payment_methods')
    .delete()
    .eq('id', id)
    .eq('user_id', customerId);
  if (error) throw dbError(error, 'cards.delete');
  if (cur.is_default) {
    const { data: rest, error: restErr } = await sb
      .from('payment_methods')
      .select('id')
      .eq('user_id', customerId)
      .order('created_at', { ascending: false })
      .limit(1);
    if (!restErr && rest && rest[0]) {
      await sb.from('payment_methods').update({ is_default: true, updated_at: new Date().toISOString() }).eq('id', rest[0].id);
    }
  }
  return { ok: true };
}

module.exports = { list, save, getById, saveTokenCard, update, setDefault, remove, normalizeCardType, legacyCardType, view };
