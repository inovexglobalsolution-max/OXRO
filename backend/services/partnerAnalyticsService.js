'use strict';

const { getSupabase } = require('../config/supabase');
const orderStore = require('./orderStore');

const WEEKDAYS = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const MONTHS = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
const STAGE_BY_STATUS = {
  processing: 0,
  shipped: 1,
  outForDelivery: 2,
  delivered: 3,
};

function norm(value) {
  return String(value || '').trim().toLowerCase();
}

function matches(order, partner) {
  if (!partner) return false;
  const name = norm(partner.restaurantName);
  if (name && norm(order.restaurantName) === name) return true;
  const id = partner.restaurantId ? String(partner.restaurantId) : '';
  return Boolean(id && String(order.restaurantId || '') === id);
}

async function forPartner(partner) {
  const all = await orderStore.all();
  return all.filter((order) => matches(order, partner));
}

function amountOf(order) {
  const bill = order.bill || {};
  const summary = order.billSummary || {};
  if (Number.isFinite(bill.grandTotalPaise)) return bill.grandTotalPaise / 100;
  if (Number.isFinite(bill.totalPaise)) return bill.totalPaise / 100;
  if (Number.isFinite(bill.total)) return bill.total;
  if (Number.isFinite(summary.grandTotalPaise)) return summary.grandTotalPaise / 100;
  return 0;
}

function timeOf(order) {
  const raw = order.createdAt || order.date;
  if (raw === 'Today') return Date.now();
  const value = Date.parse(raw);
  return Number.isFinite(value) ? value : NaN;
}

function dateKey(date) {
  const year = date.getFullYear();
  const month = String(date.getMonth() + 1).padStart(2, '0');
  const day = String(date.getDate()).padStart(2, '0');
  return `${year}-${month}-${day}`;
}

function dailyBuckets(count, now) {
  const base = new Date(now);
  base.setHours(0, 0, 0, 0);
  const out = [];
  for (let i = count - 1; i >= 0; i--) {
    const date = new Date(base);
    date.setDate(base.getDate() - i);
    const key = dateKey(date);
    out.push({ key, endKey: key, label: WEEKDAYS[(date.getDay() + 6) % 7] });
  }
  return out;
}

function weeklyBuckets(count, now) {
  const base = new Date(now);
  base.setHours(0, 0, 0, 0);
  const out = [];
  for (let i = count - 1; i >= 0; i--) {
    const end = new Date(base);
    end.setDate(base.getDate() - i * 7);
    const start = new Date(end);
    start.setDate(end.getDate() - 6);
    out.push({
      key: dateKey(start),
      endKey: dateKey(end),
      label: `W${count - i}`,
    });
  }
  return out;
}

function monthlyBuckets(count, now) {
  const base = new Date(now);
  const out = [];
  for (let i = count - 1; i >= 0; i--) {
    const start = new Date(base.getFullYear(), base.getMonth() - i, 1);
    const end = new Date(base.getFullYear(), base.getMonth() - i + 1, 0);
    out.push({
      key: dateKey(start),
      endKey: dateKey(end),
      label: MONTHS[start.getMonth()],
    });
  }
  return out;
}

function shiftedBuckets(buckets, days) {
  return buckets.map((bucket) => {
    const start = new Date(`${bucket.key}T00:00:00`);
    const end = new Date(`${bucket.endKey}T00:00:00`);
    start.setDate(start.getDate() - days);
    end.setDate(end.getDate() - days);
    return { ...bucket, key: dateKey(start), endKey: dateKey(end) };
  });
}

function windowDays(range) {
  switch (range) {
    case 'd7':
      return 7;
    case 'm3':
      return 92;
    default:
      return 28;
  }
}

function bucketsFor(range, now) {
  switch (range) {
    case 'd7':
      return dailyBuckets(7, now);
    case 'm3':
      return monthlyBuckets(3, now);
    default:
      return weeklyBuckets(4, now);
  }
}

function totalsByBuckets(orders, buckets) {
  const sums = buckets.map(() => ({ orders: 0, revenue: 0 }));
  for (const order of orders) {
    const time = timeOf(order);
    if (!Number.isFinite(time)) continue;
    const key = dateKey(new Date(time));
    const index = buckets.findIndex((bucket) => key >= bucket.key && key <= bucket.endKey);
    if (index < 0) continue;
    sums[index].orders += 1;
    sums[index].revenue += amountOf(order);
  }
  return sums;
}

function changePct(current, previous) {
  if (!previous) return 0;
  return Math.round(((current - previous) / previous) * 1000) / 10;
}

function round2(value) {
  return Math.round(value * 100) / 100;
}

function topDishes(orders) {
  const counts = new Map();
  for (const order of orders) {
    const products = Array.isArray(order.products) ? order.products : [];
    for (const product of products) {
      const name = String(product.name || product.dishName || '').trim();
      if (!name) continue;
      const quantity = Number(product.qty ?? product.quantity ?? 1);
      const count = Number.isFinite(quantity) && quantity > 0 ? quantity : 1;
      counts.set(name, (counts.get(name) || 0) + count);
    }
  }
  return [...counts.entries()]
    .sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0]))
    .slice(0, 3)
    .map(([name, orders]) => ({ name, orders }));
}

async function ratingFor(partner) {
  const sb = getSupabase();
  if (!sb) return 0;
  try {
    const name = String(partner.restaurantName || '').trim();
    let query = sb.from('order_reviews').select('restaurant_stars');
    if (name) query = query.ilike('restaurant_name', name);
    const { data, error } = await query;
    if (error || !data || !data.length) return 0;
    const stars = data
      .map((row) => Number(row.restaurant_stars))
      .filter((value) => Number.isFinite(value) && value > 0);
    if (!stars.length) return 0;
    return Math.round((stars.reduce((a, b) => a + b, 0) / stars.length) * 10) / 10;
  } catch (_) {
    return 0;
  }
}

function dashboard(orders, rating) {
  const now = new Date();
  const currentBuckets = dailyBuckets(7, now);
  const previousBuckets = shiftedBuckets(currentBuckets, 7);
  const current = totalsByBuckets(orders, currentBuckets);
  const previous = totalsByBuckets(orders, previousBuckets);
  const values = current.map((entry) => entry.revenue);
  const totalOrders = current.reduce((sum, entry) => sum + entry.orders, 0);
  const totalRevenue = values.reduce((sum, value) => sum + value, 0);
  const previousOrders = previous.reduce((sum, entry) => sum + entry.orders, 0);
  const previousRevenue = previous.reduce((sum, entry) => sum + entry.revenue, 0);
  const max = Math.max(...values, 1);
  return {
    stats: {
      totalOrders,
      ordersDeltaPct: changePct(totalOrders, previousOrders),
      totalRevenue: round2(totalRevenue),
      revenueDeltaPct: changePct(totalRevenue, previousRevenue),
      customerRating: rating,
      weeklyRevenue: values.map(round2),
      weekdayLabels: currentBuckets.map((bucket) => bucket.label),
      performanceDeltaPct: changePct(totalRevenue, previousRevenue),
      performanceBars: values.slice(-5).map((value) => round2(value / max)),
    },
    topDishes: topDishes(orders),
  };
}

function analyticsData(orders, range) {
  const now = new Date();
  const buckets = bucketsFor(range, now);
  const current = totalsByBuckets(orders, buckets);
  const previous = totalsByBuckets(orders, shiftedBuckets(buckets, windowDays(range)));
  const totalOrders = current.reduce((sum, entry) => sum + entry.orders, 0);
  const totalRevenue = current.reduce((sum, entry) => sum + entry.revenue, 0);
  const previousOrders = previous.reduce((sum, entry) => sum + entry.orders, 0);
  const previousRevenue = previous.reduce((sum, entry) => sum + entry.revenue, 0);
  return {
    bars: current.map((entry) => round2(entry.revenue)),
    labels: buckets.map((bucket) => bucket.label),
    totalOrders,
    totalRevenue: round2(totalRevenue),
    revenueDeltaPct: changePct(totalRevenue, previousRevenue),
    ordersDeltaPct: changePct(totalOrders, previousOrders),
    topDishes: topDishes(orders),
  };
}

function liveOrder(orders) {
  const active = orders.filter(
    (order) => order.status !== 'cancelled' && order.status !== 'delivered',
  );
  if (!active.length) return {};
  active.sort((a, b) => (timeOf(b) || 0) - (timeOf(a) || 0));
  const order = active[0];
  return {
    id: order.id,
    stage: STAGE_BY_STATUS[order.status] ?? 0,
    amount: round2(amountOf(order)),
    status: order.status,
  };
}

module.exports = {
  forPartner,
  ratingFor,
  dashboard,
  analyticsData,
  liveOrder,
};
