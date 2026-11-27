'use strict';

const { nowIso } = require('../utils/ids');
const { getSupabase, dbError, ensureCustomer } = require('../db/helpers');

const mine = new Map(); // customerId -> Map<orderId, rating> (fallback)
const objects = new Map(); // storage path -> Buffer (fallback)

const BUCKET = 'order-rating-photos';
const MAX_PHOTO_BYTES = 2 * 1024 * 1024;

function fromRow(r) {
  return {
    orderId: r.order_id ?? r.orderId,
    restaurantId: r.restaurant_id ?? r.restaurantId ?? null,
    restaurantName: r.restaurant_name ?? r.restaurantName ?? '',
    partnerId: r.partner_id ?? r.partnerId ?? null,
    partnerName: r.partner_name ?? r.partnerName ?? '',
    restaurantStars: Number(r.restaurant_stars ?? r.restaurantStars ?? 0),
    partnerStars: Number(r.partner_stars ?? r.partnerStars ?? 0),
    restaurantTags: r.restaurant_tags ?? r.restaurantTags ?? [],
    partnerTags: r.partner_tags ?? r.partnerTags ?? [],
    restaurantNote: r.restaurant_note ?? r.restaurantNote ?? '',
    partnerNote: r.partner_note ?? r.partnerNote ?? '',
    dishStars: r.dish_stars ?? r.dishStars ?? [],
    photoPaths: r.photo_paths ?? r.photoPaths ?? [],
    tipPaise: Number(r.tip_paise ?? r.tipPaise ?? 0),
    tipUtr: r.tip_utr ?? r.tipUtr ?? '',
    tipStatus: r.tip_status ?? r.tipStatus ?? '',
    ratedAt: r.updated_at ?? r.ratedAt ?? null,
  };
}

function parseStars(value, fallback = 0) {
  if (value === undefined || value === null) return fallback;
  const n = Number(value);
  if (!Number.isInteger(n) || n < 0 || n > 5) return null;
  return n;
}

function parseTags(value) {
  if (!Array.isArray(value)) return [];
  return value
    .filter((v) => typeof v === 'string' && v.trim())
    .map((v) => v.trim().slice(0, 80))
    .slice(0, 10);
}

function parseText(value) {
  return typeof value === 'string' ? value.trim().slice(0, 1000) : '';
}

function parseDishes(value) {
  if (!Array.isArray(value)) return [];
  const out = [];
  for (const entry of value.slice(0, 40)) {
    if (!entry || typeof entry !== 'object') continue;
    const dishId = Number(entry.dishId);
    const stars = parseStars(entry.stars, 0);
    if (!Number.isInteger(dishId) || dishId <= 0 || stars === null) continue;
    out.push({ dishId, stars });
  }
  return out;
}

function parsePhotos(value) {
  if (!Array.isArray(value)) return [];
  return value.filter((v) => typeof v === 'string').slice(0, 5);
}

async function list(customerId) {
  const sb = getSupabase();
  if (!sb) {
    const m = mine.get(customerId);
    return m ? [...m.values()].map(fromRow) : [];
  }
  await ensureCustomer(customerId);
  const { data, error } = await sb
    .from('order_reviews')
    .select('*')
    .eq('customer_id', customerId)
    .order('created_at', { ascending: false });
  if (error) throw dbError(error, 'orderRatings.list');
  return (data || []).map(fromRow);
}

async function upsert(customerId, data = {}) {
  const orderId = String(data.orderId || '').trim();
  if (!orderId) return { error: 'orderId is required', code: 400 };
  const restaurantStars = parseStars(data.restaurantStars, 0);
  const partnerStars = parseStars(data.partnerStars, 0);
  if (restaurantStars === null || partnerStars === null) {
    return { error: 'stars must be an integer between 0 and 5', code: 400 };
  }
  if (restaurantStars === 0 && partnerStars === 0) {
    return { error: 'at least one rating is required', code: 400 };
  }
  const tipPaise = data.tipPaise === undefined ? 0 : Number(data.tipPaise);
  if (!Number.isInteger(tipPaise) || tipPaise < 0) {
    return { error: 'tipPaise must be a non-negative integer', code: 400 };
  }

  const sb = getSupabase();
  let prev = null;
  if (sb) {
    await ensureCustomer(customerId);
    const { data: row, error } = await sb
      .from('order_reviews')
      .select('*')
      .eq('customer_id', customerId)
      .eq('order_id', orderId)
      .maybeSingle();
    if (error) throw dbError(error, 'orderRatings.previous');
    prev = row;
  } else {
    let m = mine.get(customerId);
    if (!m) {
      m = new Map();
      mine.set(customerId, m);
    }
    prev = m.get(orderId) || null;
  }

  const merged = {
    orderId,
    restaurantId: data.restaurantId ?? prev?.restaurant_id ?? prev?.restaurantId ?? null,
    restaurantName:
      parseText(data.restaurantName) ||
      prev?.restaurant_name ||
      prev?.restaurantName ||
      '',
    partnerId: data.partnerId ?? prev?.partner_id ?? prev?.partnerId ?? null,
    partnerName:
      parseText(data.partnerName) ||
      prev?.partner_name ||
      prev?.partnerName ||
      '',
    restaurantStars: restaurantStars || Number(prev?.restaurant_stars ?? prev?.restaurantStars ?? 0),
    partnerStars: partnerStars || Number(prev?.partner_stars ?? prev?.partnerStars ?? 0),
    restaurantTags:
      data.restaurantTags !== undefined
        ? parseTags(data.restaurantTags)
        : prev?.restaurant_tags ?? prev?.restaurantTags ?? [],
    partnerTags:
      data.partnerTags !== undefined
        ? parseTags(data.partnerTags)
        : prev?.partner_tags ?? prev?.partnerTags ?? [],
    restaurantNote:
      data.restaurantNote !== undefined
        ? parseText(data.restaurantNote)
        : prev?.restaurant_note ?? prev?.restaurantNote ?? '',
    partnerNote:
      data.partnerNote !== undefined
        ? parseText(data.partnerNote)
        : prev?.partner_note ?? prev?.partnerNote ?? '',
    dishStars:
      data.dishStars !== undefined
        ? parseDishes(data.dishStars)
        : prev?.dish_stars ?? prev?.dishStars ?? [],
    photoPaths:
      data.photoPaths !== undefined
        ? parsePhotos(data.photoPaths)
        : prev?.photo_paths ?? prev?.photoPaths ?? [],
    tipPaise: data.tipPaise !== undefined ? tipPaise : Number(prev?.tip_paise ?? prev?.tipPaise ?? 0),
    tipUtr:
      parseText(data.tipUtr) || prev?.tip_utr || prev?.tipUtr || '',
    tipStatus:
      parseText(data.tipStatus) || prev?.tip_status || prev?.tipStatus || '',
    ratedAt: nowIso(),
  };

  if (!sb) {
    mine.get(customerId).set(orderId, merged);
    return { rating: fromRow(merged) };
  }

  const { data: row, error } = await sb
    .from('order_reviews')
    .upsert(
      {
        id: `orr_${customerId}_${orderId}`,
        customer_id: customerId,
        order_id: orderId,
        restaurant_id: merged.restaurantId,
        restaurant_name: merged.restaurantName,
        partner_id: merged.partnerId,
        partner_name: merged.partnerName,
        restaurant_stars: merged.restaurantStars,
        partner_stars: merged.partnerStars,
        restaurant_tags: merged.restaurantTags,
        partner_tags: merged.partnerTags,
        restaurant_note: merged.restaurantNote,
        partner_note: merged.partnerNote,
        dish_stars: merged.dishStars,
        photo_paths: merged.photoPaths,
        tip_paise: merged.tipPaise,
        tip_utr: merged.tipUtr,
        tip_status: merged.tipStatus,
        updated_at: nowIso(),
      },
      { onConflict: 'customer_id,order_id' },
    )
    .select('*')
    .single();
  if (error) throw dbError(error, 'orderRatings.upsert');
  return { rating: fromRow(row) };
}

async function uploadPhoto(customerId, data = {}) {
  const orderId = String(data.orderId || '').trim();
  if (!orderId) return { error: 'orderId is required', code: 400 };
  const base64 = data.base64;
  if (typeof base64 !== 'string' || !base64.trim()) {
    return { error: 'base64 photo data is required', code: 400 };
  }
  if (!/^[A-Za-z0-9+/=\r\n]+$/.test(base64)) {
    return { error: 'base64 photo data is invalid', code: 400 };
  }
  const buffer = Buffer.from(base64, 'base64');
  if (!buffer.length) return { error: 'photo is empty', code: 400 };
  if (buffer.length > MAX_PHOTO_BYTES) {
    return { error: 'photo is too large (2 MB max)', code: 413 };
  }
  const mime = typeof data.mime === 'string' && data.mime.startsWith('image/')
    ? data.mime
    : 'image/jpeg';
  const index = Number.isInteger(Number(data.index)) ? Number(data.index) : 0;
  const path = `ratings/${customerId}/${orderId}/${index}-${Date.now()}-${Math.random()
    .toString(36)
    .slice(2, 8)}.jpg`;

  const sb = getSupabase();
  if (!sb) {
    objects.set(path, buffer);
    return { path };
  }
  const { error } = await sb.storage
    .from(BUCKET)
    .upload(path, buffer, { contentType: mime, upsert: false });
  if (error) return { error: `Photo upload failed: ${error.message}`, code: 502 };
  return { path };
}

function resetForTests() {
  mine.clear();
  objects.clear();
}

module.exports = {
  BUCKET,
  list,
  upsert,
  uploadPhoto,
  resetForTests,
};
