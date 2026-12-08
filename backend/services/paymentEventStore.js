'use strict';
const { getSupabase } = require('../db/helpers');
const mem = new Set();
async function seen(eventId) {
  const key = String(eventId || '');
  if (!key) return false;
  const sb = getSupabase();
  if (!sb) { if (mem.has(key)) return true; mem.add(key); return false; }
  const { data } = await sb.from('payment_events').select('event_id').eq('event_id', key).maybeSingle();
  if (data) return true;
  await sb.from('payment_events').insert({ event_id: key, event_type: 'seen' });
  return false;
}
async function record({ eventId, eventType, paymentId, razorpayOrderId, orderId, payload }) {
  const key = String(eventId || '');
  const sb = getSupabase();
  const row = { event_id: key, source: 'razorpay_webhook', event_type: String(eventType || ''), payment_id: paymentId || null, razorpay_order_id: razorpayOrderId || null, order_id: orderId || null, payload: payload || {} };
  if (!sb) { if (mem.has(key)) return false; mem.add(key); return true; }
  const { error } = await sb.from('payment_events').insert(row);
  if (error) return false;
  return true;
}
module.exports = { seen, record };