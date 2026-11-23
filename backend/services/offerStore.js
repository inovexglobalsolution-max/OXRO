'use strict';

const { nowIso, safeId } = require('../utils/ids');
const { getSupabase, dbError, ensureCustomer } = require('../db/helpers');

// In-memory fallback (tests / no Supabase credentials). No demo rows are
// seeded: offers only exist after a registered partner publishes one.
const offers = new Map();
const reads = new Map(); // `${customerId}:${offerId}` -> seenAt

const COLUMNS =
  'id, partner_id, restaurant_id, restaurant_name, title, description, discount_label, discount_percent, discount_amount, image_url, terms, valid_from, valid_until, status, created_at, updated_at';

function fromRow(r) {
  if (!r) return null;
  return {
    id: r.id,
    partnerId: r.partner_id,
    restaurantId: r.restaurant_id || null,
    restaurantName: r.restaurant_name || '',
    title: r.title || '',
    description: r.description || '',
    discountLabel: r.discount_label || '',
    discountPercent: r.discount_percent ?? null,
    discountAmount: r.discount_amount ?? null,
    imageUrl: r.image_url || null,
    terms: r.terms || '',
    validFrom: r.valid_from || null,
    validUntil: r.valid_until || null,
    status: r.status || 'active',
    createdAt: r.created_at,
    updatedAt: r.updated_at || null,
  };
}

function fromMemory(o) {
  if (!o) return null;
  return { ...o };
}

function normalizeDiscount(data) {
  const percent = Number.isFinite(Number(data.discountPercent))
    ? Math.trunc(Number(data.discountPercent))
    : null;
  const amount = Number.isFinite(Number(data.discountAmount))
    ? Math.trunc(Number(data.discountAmount))
    : null;
  const label = String(data.discountLabel || '').trim();
  if (label) return { label, percent, amount };
  if (percent != null && percent > 0) return { label: `${percent}% OFF`, percent, amount };
  if (amount != null && amount > 0) return { label: `₹${amount} OFF`, percent, amount };
  return { label: '', percent, amount };
}

function isLive(offer) {
  if (offer.status !== 'active') return false;
  const now = Date.now();
  if (offer.validFrom) {
    const from = Date.parse(offer.validFrom);
    if (Number.isFinite(from) && from > now) return false;
  }
  if (offer.validUntil) {
    const until = Date.parse(offer.validUntil);
    if (Number.isFinite(until) && until < now) return false;
  }
  return true;
}

async function listActive(customerId = '') {
  const sb = getSupabase();
  if (!sb) {
    const seen = new Set(
      [...reads.keys()]
        .filter((k) => k.startsWith(`${customerId}:`))
        .map((k) => k.slice(customerId.length + 1)),
    );
    return [...offers.values()]
      .filter(isLive)
      .sort((a, b) => String(b.createdAt).localeCompare(String(a.createdAt)))
      .map((o) => ({ ...o, unread: customerId ? !seen.has(o.id) : false }));
  }
  const { data, error } = await sb
    .from('restaurant_offers')
    .select(COLUMNS)
    .eq('status', 'active')
    .order('created_at', { ascending: false });
  if (error) throw dbError(error, 'offers.listActive');

  const rows = (data || []).map(fromRow).filter(isLive);
  if (!customerId || rows.length === 0) {
    return rows.map((o) => ({ ...o, unread: false }));
  }
  await ensureCustomer(customerId);
  const ids = rows.map((o) => o.id);
  const { data: seenRows, error: seenError } = await sb
    .from('offer_reads')
    .select('offer_id')
    .eq('customer_id', customerId)
    .in('offer_id', ids);
  if (seenError) throw dbError(seenError, 'offers.listActive.reads');
  const seen = new Set((seenRows || []).map((r) => r.offer_id));
  return rows.map((o) => ({ ...o, unread: !seen.has(o.id) }));
}

async function unreadCount(customerId) {
  if (!customerId) return 0;
  const list = await listActive(customerId);
  return list.filter((o) => o.unread).length;
}

async function markSeen(customerId, offerIds) {
  if (!customerId) return { error: 'customerId is required', code: 400 };
  const active = await listActive(customerId);
  const activeIds = new Set(active.map((o) => o.id));
  const ids = Array.isArray(offerIds) && offerIds.length
    ? offerIds.map(String).filter((id) => activeIds.has(id))
    : [...activeIds];
  if (ids.length === 0) return { updated: 0, unreadCount: 0 };

  const sb = getSupabase();
  if (!sb) {
    const now = nowIso();
    for (const id of ids) reads.set(`${customerId}:${id}`, now);
    return { updated: ids.length, unreadCount: await unreadCount(customerId) };
  }
  await ensureCustomer(customerId);
  const rows = ids.map((id) => ({ customer_id: customerId, offer_id: id }));
  const { error } = await sb
    .from('offer_reads')
    .upsert(rows, { onConflict: 'customer_id,offer_id' });
  if (error) throw dbError(error, 'offers.markSeen');
  return { updated: ids.length, unreadCount: await unreadCount(customerId) };
}

async function create(partnerId, restaurantName, data = {}) {
  const title = String(data.title || '').trim();
  if (!title) return { error: 'title is required', code: 400 };
  const discount = normalizeDiscount(data);
  const now = nowIso();
  const record = {
    id: safeId(data.id, 'off'),
    partnerId,
    restaurantId: data.restaurantId ? String(data.restaurantId).trim() : null,
    restaurantName: String(data.restaurantName || restaurantName || '').trim(),
    title: title.slice(0, 120),
    description: String(data.description || '').slice(0, 600),
    discountLabel: discount.label,
    discountPercent: discount.percent,
    discountAmount: discount.amount,
    imageUrl: data.imageUrl ? String(data.imageUrl).trim() : null,
    terms: String(data.terms || '').slice(0, 1200),
    validFrom: data.validFrom || null,
    validUntil: data.validUntil || null,
    status: ['active', 'paused', 'expired'].includes(data.status)
      ? data.status
      : 'active',
    createdAt: now,
    updatedAt: now,
  };

  const sb = getSupabase();
  if (!sb) {
    if (offers.has(record.id)) {
      return { error: 'An offer with this id already exists', code: 409 };
    }
    offers.set(record.id, record);
    return { offer: { ...record } };
  }
  const { data: row, error } = await sb
    .from('restaurant_offers')
    .insert({
      id: record.id,
      partner_id: record.partnerId,
      restaurant_id: record.restaurantId,
      restaurant_name: record.restaurantName,
      title: record.title,
      description: record.description,
      discount_label: record.discountLabel,
      discount_percent: record.discountPercent,
      discount_amount: record.discountAmount,
      image_url: record.imageUrl,
      terms: record.terms,
      valid_from: record.validFrom,
      valid_until: record.validUntil,
      status: record.status,
      updated_at: now,
    })
    .select(COLUMNS)
    .single();
  if (error) throw dbError(error, 'offers.create');
  return { offer: fromRow(row) };
}

async function listByPartner(partnerId) {
  const sb = getSupabase();
  if (!sb) {
    return [...offers.values()]
      .filter((o) => o.partnerId === partnerId)
      .sort((a, b) => String(b.createdAt).localeCompare(String(a.createdAt)))
      .map((o) => ({ ...o }));
  }
  const { data, error } = await sb
    .from('restaurant_offers')
    .select(COLUMNS)
    .eq('partner_id', partnerId)
    .order('created_at', { ascending: false });
  if (error) throw dbError(error, 'offers.listByPartner');
  return (data || []).map(fromRow);
}

async function update(partnerId, id, patch = {}) {
  const sb = getSupabase();
  const now = nowIso();
  if (!sb) {
    const existing = offers.get(id);
    if (!existing || existing.partnerId !== partnerId) {
      return { error: 'Offer not found', code: 404 };
    }
    const discount = normalizeDiscount({
      discountLabel: patch.discountLabel ?? existing.discountLabel,
      discountPercent: patch.discountPercent ?? existing.discountPercent,
      discountAmount: patch.discountAmount ?? existing.discountAmount,
    });
    const next = {
      ...existing,
      title: patch.title != null ? String(patch.title).trim().slice(0, 120) : existing.title,
      description:
        patch.description != null
          ? String(patch.description).slice(0, 600)
          : existing.description,
      restaurantId:
        patch.restaurantId != null ? String(patch.restaurantId).trim() : existing.restaurantId,
      restaurantName:
        patch.restaurantName != null
          ? String(patch.restaurantName).trim()
          : existing.restaurantName,
      discountLabel: discount.label,
      discountPercent: discount.percent,
      discountAmount: discount.amount,
      imageUrl: patch.imageUrl != null ? String(patch.imageUrl).trim() : existing.imageUrl,
      terms: patch.terms != null ? String(patch.terms).slice(0, 1200) : existing.terms,
      validFrom: patch.validFrom !== undefined ? patch.validFrom : existing.validFrom,
      validUntil: patch.validUntil !== undefined ? patch.validUntil : existing.validUntil,
      status:
        patch.status && ['active', 'paused', 'expired'].includes(patch.status)
          ? patch.status
          : existing.status,
      updatedAt: now,
    };
    if (!next.title) return { error: 'title is required', code: 400 };
    offers.set(id, next);
    return { offer: { ...next } };
  }

  const { data: existingRow, error: findError } = await sb
    .from('restaurant_offers')
    .select(COLUMNS)
    .eq('id', id)
    .eq('partner_id', partnerId)
    .maybeSingle();
  if (findError) throw dbError(findError, 'offers.update.find');
  if (!existingRow) return { error: 'Offer not found', code: 404 };
  const existing = fromRow(existingRow);
  const discount = normalizeDiscount({
    discountLabel: patch.discountLabel ?? existing.discountLabel,
    discountPercent: patch.discountPercent ?? existing.discountPercent,
    discountAmount: patch.discountAmount ?? existing.discountAmount,
  });
  const next = {
    title: patch.title != null ? String(patch.title).trim().slice(0, 120) : existing.title,
    description:
      patch.description != null
        ? String(patch.description).slice(0, 600)
        : existing.description,
    restaurant_id:
      patch.restaurantId != null ? String(patch.restaurantId).trim() : existing.restaurantId,
    restaurant_name:
      patch.restaurantName != null
        ? String(patch.restaurantName).trim()
        : existing.restaurantName,
    discount_label: discount.label,
    discount_percent: discount.percent,
    discount_amount: discount.amount,
    image_url: patch.imageUrl != null ? String(patch.imageUrl).trim() : existing.imageUrl,
    terms: patch.terms != null ? String(patch.terms).slice(0, 1200) : existing.terms,
    valid_from: patch.validFrom !== undefined ? patch.validFrom : existing.validFrom,
    valid_until: patch.validUntil !== undefined ? patch.validUntil : existing.validUntil,
    status:
      patch.status && ['active', 'paused', 'expired'].includes(patch.status)
        ? patch.status
        : existing.status,
    updated_at: now,
  };
  if (!next.title) return { error: 'title is required', code: 400 };
  const { data: row, error } = await sb
    .from('restaurant_offers')
    .update(next)
    .eq('id', id)
    .eq('partner_id', partnerId)
    .select(COLUMNS)
    .maybeSingle();
  if (error) throw dbError(error, 'offers.update');
  if (!row) return { error: 'Offer not found', code: 404 };
  return { offer: fromRow(row) };
}

function resetForTests() {
  offers.clear();
  reads.clear();
}

module.exports = {
  listActive,
  unreadCount,
  markSeen,
  create,
  listByPartner,
  update,
  resetForTests,
};
