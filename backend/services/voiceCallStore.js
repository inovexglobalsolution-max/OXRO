'use strict';

const { getSupabase, dbError, ensureCustomer } = require('../db/helpers');
const { newId, nowIso } = require('../utils/ids');

const calls = new Map();
const byAttempt = new Map();

const COLUMNS = [
  'id', 'customer_id', 'order_id', 'ticket_id', 'attempt_id', 'direction',
  'status', 'outcome', 'escalation_status', 'callback_required', 'callback_state',
  'agent_phone_number', 'app_id', 'app_version', 'duration_seconds',
  'started_at', 'ended_at', 'failure_reason', 'transcript', 'final_variables',
  'phone_masked', 'created_at', 'updated_at',
].join(', ');

const FINAL = new Set(['completed', 'failed', 'escalated', 'callback_required']);

function maskPhone(value) {
  if (typeof value !== 'string' || value.length < 5) return null;
  return `${value.slice(0, 3)}******${value.slice(-4)}`;
}

function fromRow(r) {
  if (!r) return null;
  return {
    id: r.id,
    customerId: r.customer_id,
    orderId: r.order_id || null,
    ticketId: r.ticket_id || null,
    attemptId: r.attempt_id || null,
    direction: r.direction || 'outbound',
    status: r.status,
    outcome: r.outcome || null,
    escalationStatus: r.escalation_status || null,
    callbackRequired: Boolean(r.callback_required),
    callbackState: r.callback_state || 'none',
    agentPhoneNumber: r.agent_phone_number || null,
    appId: r.app_id || null,
    appVersion: r.app_version || null,
    durationSeconds: r.duration_seconds ?? null,
    startedAt: r.started_at || null,
    endedAt: r.ended_at || null,
    failureReason: r.failure_reason || null,
    transcript: r.transcript || null,
    finalVariables: r.final_variables || null,
    phoneMasked: r.phone_masked || null,
    createdAt: r.created_at,
    updatedAt: r.updated_at,
  };
}

function toRow(c) {
  return {
    id: c.id,
    customer_id: c.customerId || 'guest',
    order_id: c.orderId || null,
    ticket_id: c.ticketId || null,
    attempt_id: c.attemptId || null,
    direction: c.direction || 'outbound',
    status: c.status,
    outcome: c.outcome || null,
    escalation_status: c.escalationStatus || null,
    callback_required: c.callbackRequired === true,
    callback_state: c.callbackState || 'none',
    agent_phone_number: c.agentPhoneNumber || null,
    app_id: c.appId || null,
    app_version: c.appVersion || null,
    duration_seconds: c.durationSeconds ?? null,
    started_at: c.startedAt || null,
    ended_at: c.endedAt || null,
    failure_reason: c.failureReason ? String(c.failureReason).slice(0, 300) : null,
    transcript: c.transcript || null,
    final_variables: c.finalVariables || null,
    phone_masked: c.phoneMasked || null,
    created_at: c.createdAt || nowIso(),
    updated_at: c.updatedAt || nowIso(),
  };
}

async function create(record) {
  const now = nowIso();
  const call = {
    id: newId('call'),
    customerId: record.customerId || 'guest',
    orderId: record.orderId || null,
    ticketId: record.ticketId || null,
    attemptId: record.attemptId || null,
    direction: record.direction || 'outbound',
    status: 'initiating',
    outcome: null,
    escalationStatus: null,
    callbackRequired: false,
    callbackState: 'pending',
    agentPhoneNumber: record.agentPhoneNumber || null,
    appId: record.appId || null,
    appVersion: record.appVersion || null,
    durationSeconds: null,
    startedAt: null,
    endedAt: null,
    failureReason: null,
    transcript: null,
    finalVariables: null,
    phoneMasked: maskPhone(record.phone) || null,
    createdAt: now,
    updatedAt: now,
  };
  const sb = getSupabase();
  if (!sb) {
    calls.set(call.id, call);
    if (call.attemptId) byAttempt.set(call.attemptId, call.id);
    return call;
  }
  await ensureCustomer(call.customerId);
  const { data, error } = await sb.from('support_calls').insert(toRow(call)).select(COLUMNS).single();
  if (error) throw dbError(error, 'voiceCall.create');
  return fromRow(data);
}

async function get(id, customerId) {
  const sb = getSupabase();
  if (!sb) {
    const call = calls.get(String(id || ''));
    if (!call || (customerId && call.customerId !== customerId)) return null;
    return call;
  }
  let q = sb.from('support_calls').select(COLUMNS).eq('id', String(id || ''));
  if (customerId) q = q.eq('customer_id', customerId);
  const { data, error } = await q.maybeSingle();
  if (error) throw dbError(error, 'voiceCall.get');
  return fromRow(data);
}

async function findByAttempt(attemptId) {
  if (!attemptId) return null;
  const sb = getSupabase();
  if (!sb) {
    const id = byAttempt.get(String(attemptId));
    return id ? calls.get(id) || null : null;
  }
  const { data, error } = await sb
    .from('support_calls')
    .select(COLUMNS)
    .eq('attempt_id', String(attemptId))
    .maybeSingle();
  if (error) throw dbError(error, 'voiceCall.findByAttempt');
  return fromRow(data);
}

async function patch(id, changes) {
  const sb = getSupabase();
  if (!sb) {
    const call = calls.get(id);
    if (!call) return null;
    Object.assign(call, changes, { updatedAt: nowIso() });
    if (call.attemptId) byAttempt.set(call.attemptId, call.id);
    return call;
  }
  const row = {};
  const map = {
    attemptId: 'attempt_id',
    status: 'status',
    outcome: 'outcome',
    escalationStatus: 'escalation_status',
    callbackRequired: 'callback_required',
    callbackState: 'callback_state',
    durationSeconds: 'duration_seconds',
    startedAt: 'started_at',
    endedAt: 'ended_at',
    failureReason: 'failure_reason',
    transcript: 'transcript',
    finalVariables: 'final_variables',
  };
  for (const [key, column] of Object.entries(map)) {
    if (changes[key] !== undefined) row[column] = changes[key];
  }
  row.updated_at = nowIso();
  const { data, error } = await sb
    .from('support_calls')
    .update(row)
    .eq('id', id)
    .select(COLUMNS)
    .maybeSingle();
  if (error) throw dbError(error, 'voiceCall.patch');
  return fromRow(data);
}

async function activeFor(customerId, { ticketId = null, withinMs = 30 * 60 * 1000 } = {}) {
  const cutoff = Date.now() - withinMs;
  const sb = getSupabase();
  if (!sb) {
    const rows = [...calls.values()].filter(
      (c) =>
        c.customerId === customerId &&
        new Date(c.createdAt).getTime() >= cutoff &&
        !FINAL.has(c.status) &&
        (!ticketId || c.ticketId === ticketId),
    );
    return rows[0] || null;
  }
  const { data, error } = await sb
    .from('support_calls')
    .select(COLUMNS)
    .eq('customer_id', customerId)
    .gte('created_at', new Date(cutoff).toISOString())
    .in('status', ['initiating', 'calling'])
    .order('created_at', { ascending: false })
    .limit(1);
  if (error) throw dbError(error, 'voiceCall.activeFor');
  return data && data.length ? fromRow(data[0]) : null;
}

function deriveOutcome(status, variables) {
  const raw = String(
    (variables && (variables.oxro_outcome || variables.outcome || variables.disposition)) || '',
  ).toLowerCase();
  if (status === 'connected') {
    if (raw.includes('human') || raw.includes('transfer') || raw.includes('escalat')) {
      return {
        status: 'escalated',
        outcome: 'escalated',
        escalationStatus: 'escalated',
        callbackRequired: false,
      };
    }
    if (raw.includes('callback')) {
      return {
        status: 'callback_required',
        outcome: 'callback_needed',
        escalationStatus: null,
        callbackRequired: true,
      };
    }
    if (raw.includes('resolved')) {
      return {
        status: 'completed',
        outcome: 'resolved',
        escalationStatus: null,
        callbackRequired: false,
      };
    }
    return {
      status: 'completed',
      outcome: 'callback_needed',
      escalationStatus: null,
      callbackRequired: true,
    };
  }
  if (status === 'no_answer' || status === 'busy') {
    return {
      status: 'callback_required',
      outcome: 'callback_needed',
      escalationStatus: null,
      callbackRequired: true,
    };
  }
  return {
    status: 'failed',
    outcome: 'callback_needed',
    escalationStatus: null,
    callbackRequired: true,
  };
}

async function applyWebhook(payload) {
  const attemptId = payload.attempt_id || payload.interaction_id || null;
  let call = await findByAttempt(attemptId);
  if (!call) {
    const meta = payload.webhook_config && payload.webhook_config.metadata;
    call = await create({
      customerId: (meta && meta.customer_id) || 'guest',
      ticketId: (meta && meta.ticket_id) || null,
      attemptId,
      direction: payload.channel_direction || 'inbound',
      phone: payload.user_phone_number,
      agentPhoneNumber: (payload.channel_info && payload.channel_info.agent_phone_number) || null,
      appId: payload.app_id || null,
      appVersion: payload.app_version || null,
    });
  }
  if (FINAL.has(call.status)) return { call, duplicate: true };
  const providerStatus = payload.status || (payload.interaction_id ? 'connected' : 'failed');
  const derived = deriveOutcome(providerStatus, payload.final_agent_variables);
  return {
    call: await patch(call.id, {
      attemptId: call.attemptId || attemptId,
      status: derived.status,
      outcome: derived.outcome,
      escalationStatus: derived.escalationStatus,
      callbackRequired: derived.callbackRequired,
      callbackState: derived.status === 'failed' ? 'failed' : derived.status,
      durationSeconds: payload.duration ?? null,
      startedAt: payload.start_datetime || null,
      endedAt: payload.end_datetime || null,
      failureReason: payload.failure_reason || null,
      transcript: payload.interaction_transcript || null,
      finalVariables: payload.final_agent_variables || null,
    }),
    duplicate: false,
  };
}

async function list({ customerId = null, limit = 50 } = {}) {
  const sb = getSupabase();
  if (!sb) {
    const rows = [...calls.values()]
      .filter((c) => !customerId || c.customerId === customerId)
      .sort((a, b) => new Date(b.createdAt) - new Date(a.createdAt));
    return rows.slice(0, limit);
  }
  let q = sb.from('support_calls').select(COLUMNS).order('created_at', { ascending: false }).limit(limit);
  if (customerId) q = q.eq('customer_id', customerId);
  const { data, error } = await q;
  if (error) throw dbError(error, 'voiceCall.list');
  return (data || []).map(fromRow);
}

function resetForTests() {
  calls.clear();
  byAttempt.clear();
}

module.exports = {
  create,
  get,
  findByAttempt,
  patch,
  activeFor,
  applyWebhook,
  list,
  resetForTests,
  maskPhone,
};
