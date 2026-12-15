'use strict';

const { nowIso, newId } = require('../utils/ids');

const itemsByPartner = new Map();

function fromRow(item) {
  if (!item) return null;
  return {
    id: item.id,
    partnerId: item.partnerId,
    name: item.name || '',
    price: Number(item.price) || 0,
    category: item.category || 'Veg',
    orders: Number(item.orders) || 0,
    imageAsset: item.imageAsset || '',
    imageUrl: item.imageUrl || null,
    gstPercent: Number.isFinite(Number(item.gstPercent)) ? Number(item.gstPercent) : 1,
    isAvailable: item.isAvailable !== false,
    createdAt: item.createdAt,
    updatedAt: item.updatedAt,
  };
}

function bucket(partnerId) {
  if (!itemsByPartner.has(partnerId)) itemsByPartner.set(partnerId, new Map());
  return itemsByPartner.get(partnerId);
}

function normalize(data = {}, existing = null) {
  const name = String(data.name ?? existing?.name ?? '').trim();
  const price = Number(data.price ?? existing?.price ?? 0);
  const category = String(data.category ?? existing?.category ?? 'Veg').trim();
  if (!name) return { error: 'name is required', code: 400 };
  if (!Number.isFinite(price) || price < 0) return { error: 'price must be a valid number', code: 400 };
  if (!['Veg', 'Non-Veg'].includes(category)) return { error: 'category must be Veg or Non-Veg', code: 400 };
  const gstPercent = Number(data.gstPercent ?? existing?.gstPercent ?? 1);
  return {
    value: {
      name,
      price,
      category,
      orders: Number(existing?.orders ?? 0),
      imageAsset: String(data.imageAsset ?? existing?.imageAsset ?? '').trim(),
      imageUrl: data.imageUrl == null ? (existing?.imageUrl ?? null) : String(data.imageUrl).trim() || null,
      gstPercent: Number.isFinite(gstPercent) && gstPercent >= 0 ? gstPercent : 1,
      isAvailable: typeof data.isAvailable === 'boolean' ? data.isAvailable : (existing?.isAvailable !== false),
    },
  };
}

async function list(partnerId) {
  return [...bucket(partnerId).values()].map(fromRow).sort((a, b) => String(b.updatedAt).localeCompare(String(a.updatedAt)));
}

async function create(partnerId, data) {
  const normalized = normalize(data);
  if (normalized.error) return { error: normalized.error, code: normalized.code };
  const now = nowIso();
  const item = { id: newId('dish'), partnerId, ...normalized.value, createdAt: now, updatedAt: now };
  bucket(partnerId).set(item.id, item);
  return { item: fromRow(item) };
}

async function update(partnerId, id, data) {
  const store = bucket(partnerId);
  const existing = store.get(id);
  if (!existing) return { error: 'Menu item not found', code: 404 };
  const normalized = normalize({ ...existing, ...data }, existing);
  if (normalized.error) return { error: normalized.error, code: normalized.code };
  const item = { ...existing, ...normalized.value, updatedAt: nowIso() };
  store.set(id, item);
  return { item: fromRow(item) };
}

async function setAvailability(partnerId, id, isAvailable) {
  const store = bucket(partnerId);
  const existing = store.get(id);
  if (!existing) return { error: 'Menu item not found', code: 404 };
  const item = { ...existing, isAvailable: !!isAvailable, updatedAt: nowIso() };
  store.set(id, item);
  return { item: fromRow(item) };
}

async function remove(partnerId, id) {
  const store = bucket(partnerId);
  if (!store.has(id)) return { error: 'Menu item not found', code: 404 };
  store.delete(id);
  return { deleted: true };
}

function resetForTests() {
  itemsByPartner.clear();
}

module.exports = { list, create, update, setAvailability, remove, resetForTests };
