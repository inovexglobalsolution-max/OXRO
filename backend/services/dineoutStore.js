'use strict';

const { nowIso, safeId } = require('../utils/ids');
const { getSupabase, dbError, ensureCustomer } = require('../db/helpers');

const bookings = new Map(); // customerId -> [booking] (fallback)

function fromRow(r) {
  return {
    id: r.id,
    restaurantId: r.restaurant_id,
    customerName: r.customer_name || null,
    customerPhone: r.customer_phone || null,
    guests: r.guests,
    slot: r.slot,
    bookingDate: r.booking_date || null,
    bookingTime: r.booking_time || null,
    bookingStatus: r.booking_status || 'confirmed',
    specialRequest: r.special_request || r.note || null,
    note: r.note,
    paymentId: r.payment_id || null,
    paymentStatus: r.payment_status || 'pending',
    amountPaise: r.amount_paise ?? null,
    createdAt: r.created_at,
    updatedAt: r.updated_at || null,
  };
}

async function findByPayment(customerId, paymentId) {
  const sb = getSupabase();
  if (!sb) {
    const list0 = bookings.get(customerId) || [];
    return list0.find((b) => b.paymentId === paymentId) || null;
  }
  const { data, error } = await sb
    .from('dineout_bookings')
    .select('*')
    .eq('payment_id', paymentId)
    .eq('customer_id', customerId)
    .maybeSingle();
  if (error) throw dbError(error, 'dineout.findByPayment');
  return data ? fromRow(data) : null;
}

async function list(customerId) {
  const sb = getSupabase();
  if (!sb) return bookings.get(customerId) || [];
  await ensureCustomer(customerId);
  const { data, error } = await sb
    .from('dineout_bookings')
    .select('*')
    .eq('customer_id', customerId)
    .order('created_at', { ascending: false });
  if (error) throw dbError(error, 'dineout.list');
  return (data || []).map(fromRow);
}

async function create(customerId, data = {}) {
  const restaurantId = String(data.restaurantId || '').trim();
  if (!restaurantId) return { error: 'restaurantId is required', code: 400 };
  const guests = Number(data.guests);
  if (!Number.isInteger(guests) || guests <= 0) {
    return { error: 'guests must be a positive integer', code: 400 };
  }
  const slot = String(data.slot || '').trim();
  if (!slot) return { error: 'slot is required', code: 400 };

  const paymentId = String(data.paymentId || data.payment_id || '').trim();
  if (paymentId) {
    const existing = await findByPayment(customerId, paymentId);
    if (existing) return { booking: existing, duplicate: true };
  }
  const paymentStatus = String(data.paymentStatus || data.payment_status || 'pending').trim();
  const rawAmount = data.amountPaise ?? data.amount_paise;
  const amountPaise = Number.isFinite(Number(rawAmount)) && Number(rawAmount) > 0
    ? Math.trunc(Number(rawAmount))
    : null;

  const record = {
    id: safeId(data.id, 'bkg'),
    restaurantId,
    customerName: String(data.customerName || data.customer_name || '').trim() || null,
    customerPhone: String(data.customerPhone || data.customer_phone || '').trim() || null,
    guests,
    slot,
    bookingDate: data.bookingDate || data.booking_date || null,
    bookingTime: data.bookingTime || data.booking_time || null,
    bookingStatus: String(data.bookingStatus || data.booking_status || 'confirmed').trim(),
    specialRequest: String(data.specialRequest || data.special_request || data.note || '').slice(0, 300) || null,
    note: String(data.note || '').slice(0, 300) || null,
    paymentId: paymentId || null,
    paymentStatus,
    amountPaise,
    createdAt: nowIso(),
  };

  const sb = getSupabase();
  if (!sb) {
    const list0 = bookings.get(customerId) || [];
    list0.unshift(record);
    bookings.set(customerId, list0);
    return { booking: record };
  }
  await ensureCustomer(customerId);
  const { data: row, error } = await sb
    .from('dineout_bookings')
    .insert({
      id: record.id,
      customer_id: customerId,
      restaurant_id: record.restaurantId,
      customer_name: record.customerName,
      customer_phone: record.customerPhone,
      guests: record.guests,
      slot: record.slot,
      booking_date: record.bookingDate,
      booking_time: record.bookingTime,
      booking_status: record.bookingStatus,
      special_request: record.specialRequest,
      note: record.note,
      payment_id: record.paymentId,
      payment_status: record.paymentStatus,
      amount_paise: record.amountPaise,
    })
    .select('*')
    .single();
  if (error) {
    // Unique violation on payment_id → return the existing booking (idempotent).
    if (paymentId && (String(error.code) === '23505' || /duplicate key/i.test(String(error.message || '')))) {
      const existing = await findByPayment(customerId, paymentId);
      if (existing) return { booking: existing, duplicate: true };
    }
    throw dbError(error, 'dineout.create');
  }
  return { booking: fromRow(row) };
}

async function cancel(customerId, id) {
  const bookingId = String(id || '').trim();
  if (!bookingId) return { error: 'Booking id is required', code: 400 };
  const sb = getSupabase();
  if (!sb) {
    const list0 = bookings.get(customerId) || [];
    const r = list0.find((b) => b.id === bookingId);
    if (!r) return { error: 'Booking not found', code: 404 };
    if (r.bookingStatus === 'cancelled') {
      r.updatedAt = nowIso();
      return { booking: r, duplicate: true };
    }
    r.bookingStatus = 'cancelled';
    r.updatedAt = nowIso();
    return { booking: r };
  }
  const { data: r, error: rErr } = await sb
    .from('dineout_bookings')
    .select('*')
    .eq('id', bookingId)
    .eq('customer_id', customerId)
    .maybeSingle();
  if (rErr) throw dbError(rErr, 'dineout.cancel.read');
  if (!r) return { error: 'Booking not found', code: 404 };
  if (r.booking_status === 'cancelled') {
    return { booking: fromRow(r), duplicate: true };
  }
  const { data, error } = await sb
    .from('dineout_bookings')
    .update({ booking_status: 'cancelled', updated_at: nowIso() })
    .eq('id', bookingId)
    .select('*')
    .single();
  if (error) throw dbError(error, 'dineout.cancel');
  return { booking: fromRow(data) };
}

function resetForTests() {
  bookings.clear();
}

module.exports = { list, create, resetForTests, findByPayment, cancel };
