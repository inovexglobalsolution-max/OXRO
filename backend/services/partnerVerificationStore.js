'use strict';

const { getSupabase } = require('../config/supabase');

const local = new Map();
const STATUSES = new Set(['pending', 'underReview', 'approved', 'rejected', 'resubmissionRequired']);

function getClient() {
  try { return getSupabase(); } catch (_) { return null; }
}

function normalize(row) {
  if (!row) return null;
  const status = STATUSES.has(row.status) ? row.status : 'pending';
  return {
    partnerId: row.partner_id || row.partnerId,
    status,
    draft: row.payload && typeof row.payload === 'object' ? row.payload : {},
    remarks: row.review_notes || row.remarks || '',
    submittedAt: row.submitted_at || row.submittedAt || null,
    updatedAt: row.updated_at || row.updatedAt || null,
  };
}

function publicSubmission(row) {
  const r = normalize(row);
  if (!r) return null;
  // normalize() expects raw DB rows; handle already-normalized objects too.
  const draft = (row && typeof row.draft === 'object' && row.draft) || r.draft || {};
  return {
    draft,
    submittedAt: r.submittedAt,
    status: r.status,
    remarks: r.remarks,
  };
}

async function get(partnerId) {
  const supabase = getClient();
  if (!supabase) return local.get(partnerId) || null;
  const { data, error } = await supabase
    .from('partner_verifications')
    .select('partner_id, status, payload, review_notes, submitted_at, updated_at')
    .eq('partner_id', partnerId)
    .maybeSingle();
  if (error) {
    if (error.code === 'PGRST116') return null;
    throw error;
  }
  return data ? normalize(data) : null;
}

async function upsert(partnerId, { payload, status = 'pending', reviewNotes = null, submittedAt = new Date().toISOString() }) {
  const row = {
    partner_id: partnerId,
    status: STATUSES.has(status) ? status : 'pending',
    payload: payload && typeof payload === 'object' ? payload : {},
    review_notes: reviewNotes || null,
    submitted_at: submittedAt,
    updated_at: new Date().toISOString(),
  };
  const supabase = getClient();
  if (!supabase) {
    local.set(partnerId, normalize({ ...row }));
    return local.get(partnerId);
  }
  const { data, error } = await supabase
    .from('partner_verifications')
    .upsert(row, { onConflict: 'partner_id' })
    .select('partner_id, status, payload, review_notes, submitted_at, updated_at')
    .single();
  if (error) throw error;
  return normalize(data);
}

async function updateStatus(partnerId, { status, reviewNotes }) {
  const current = await get(partnerId);
  if (!current) return null;
  return upsert(partnerId, {
    payload: current.draft,
    status: STATUSES.has(status) ? status : current.status,
    reviewNotes: reviewNotes !== undefined ? reviewNotes : current.remarks,
    submittedAt: current.submittedAt || new Date().toISOString(),
  });
}

function resetForTests() { local.clear(); }

module.exports = { STATUSES, get, upsert, updateStatus, publicSubmission, resetForTests };
