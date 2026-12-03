'use strict';

const { safeId } = require('../utils/ids');
const { getSupabase, dbError, ensureCustomer } = require('../db/helpers');

const books = new Map(); // in-memory fallback

function book(customerId) {
  let b = books.get(customerId);
  if (!b) {
    b = new Map();
    books.set(customerId, b);
  }
  return b;
}

function view(row) {
  return {
    id: row.id,
    network: row.network,
    last4: row.last4,
    cardType: row.card_type || row.cardType || 'Card',
    maskedNumber: `•••• ${row.last4}`,
    tokenId: row.token_id || row.tokenId || null,
  };
}

async function list(customerId) {
  const sb = getSupabase();
  if (!sb) {
    return { cards: [...book(customerId).values()].map(view) };
  }
  await ensureCustomer(customerId);
  const { data, error } = await sb
    .from('saved_cards')
    .select('id, network, last4, card_type, token_id, created_at')
    .eq('customer_id', customerId)
    .order('created_at', { ascending: false });
  if (error) throw dbError(error, 'cards.list');
  return { cards: (data || []).map(view) };
}

async function save(customerId, card) {
  const row = {
    id: safeId(card.id, 'card'),
    customer_id: customerId,
    token_id: card.tokenId,
    network: card.network,
    last4: String(card.last4).slice(-4),
    card_type: card.cardType || 'Card',
  };
  const sb = getSupabase();
  if (!sb) {
    const b = book(customerId);
    const stored = { ...row, created_at: new Date().toISOString() };
    b.set(row.id, stored);
    return { card: view(stored) };
  }
  await ensureCustomer(customerId);
  const { data, error } = await sb
    .from('saved_cards')
    .insert(row)
    .select('id, network, last4, card_type, token_id, created_at')
    .single();
  if (error) throw dbError(error, 'cards.save');
  return { card: view(data) };
}

module.exports = { list, save };
