'use strict';

const { getSupabase, dbError } = require('../db/helpers');

const INITIAL_DELIVERY_SLABS = [
  { maxKm: 2, feePaise: 2500 },
  { maxKm: 3, feePaise: 3300 },
  { maxKm: 4, feePaise: 4100 },
  { maxKm: 5, feePaise: 4900 },
  { maxKm: 6, feePaise: 5700 },
  { maxKm: 7, feePaise: 6500 },
  { maxKm: 9, feePaise: 7300 },
];
const INITIAL_DELIVERY_ABOVE_9KM = { baseFeePaise: 7300, extraPerKmPaise: 800 };

const INITIAL = {
  version: 1,
  effectiveFromIso: '2026-01-01T00:00:00Z',
  commissionBps: 500,
  platformFeePaise: 1439,
  customerDeliveryFeePaise: 4000,
  customerPackagingFeePaise: 0,
  customerGstBps: 500,
  foodGstBps: 500,
  deliveryGstBps: 500,
  platformGstBps: 1800,
  platformGstPaise: 270,
  codFeePaise: 300,
  codGstBps: 1800,
  codGstPaise: 72,
  commissionGstBps: 1800,
  tdsBps: 100,
  basePayoutPaise: 2500,
  includedDistanceMetres: 3000,
  perKmPaise: 700,
  stackingBonusPaise: 0,
  freeWaitingMinutes: 5,
  waitingCompPerMinutePaise: 0,
  peakWindows: [],
  specialIncentives: [],
  deliverySlabsPaise: INITIAL_DELIVERY_SLABS,
  deliveryAbove9KmPaise: INITIAL_DELIVERY_ABOVE_9KM,
};

let config = { ...INITIAL }; // in-memory fallback

const NUMERIC_FIELDS = Object.keys(INITIAL).filter(
  (k) => typeof INITIAL[k] === 'number' && k !== 'version',
);

async function get() {
  const sb = getSupabase();
  if (!sb) return { ...config, peakWindows: [...config.peakWindows] };
  const { data, error } = await sb
    .from('pricing_config')
    .select('config')
    .eq('id', 1)
    .maybeSingle();
  if (error) throw dbError(error, 'pricing.get');
  if (!data) return { ...INITIAL, peakWindows: [], specialIncentives: [] };
  return data.config;
}

function validateSlabs(slabs) {
  if (!Array.isArray(slabs) || slabs.length === 0) {
    return { error: 'deliverySlabsPaise must be a non-empty array' };
  }
  let prev = -1;
  for (const slab of slabs) {
    const maxKm = Number(slab && slab.maxKm);
    const feePaise = Number(slab && slab.feePaise);
    if (!Number.isFinite(maxKm) || maxKm <= prev) {
      return { error: 'deliverySlabsPaise.maxKm must be ascending' };
    }
    if (!Number.isInteger(feePaise) || feePaise < 0) {
      return { error: 'deliverySlabsPaise.feePaise must be a non-negative integer' };
    }
    prev = maxKm;
  }
  return null;
}

function validate(patch) {
  for (const key of NUMERIC_FIELDS) {
    if (patch[key] === undefined) continue;
    const v = Number(patch[key]);
    if (!Number.isInteger(v) || v < 0) {
      return { error: `${key} must be a non-negative integer` };
    }
  }
  if (patch.commissionBps !== undefined && Number(patch.commissionBps) > 10000) {
    return { error: 'commissionBps must be <= 10000' };
  }
  if (patch.deliverySlabsPaise !== undefined) {
    const err = validateSlabs(patch.deliverySlabsPaise);
    if (err) return err;
  }
  if (patch.deliveryAbove9KmPaise !== undefined) {
    const d = patch.deliveryAbove9KmPaise || {};
    const baseFeePaise = Number(d.baseFeePaise);
    const extraPerKmPaise = Number(d.extraPerKmPaise);
    if (!Number.isInteger(baseFeePaise) || baseFeePaise < 0) {
      return { error: 'deliveryAbove9KmPaise.baseFeePaise must be a non-negative integer' };
    }
    if (!Number.isInteger(extraPerKmPaise) || extraPerKmPaise < 0) {
      return { error: 'deliveryAbove9KmPaise.extraPerKmPaise must be a non-negative integer' };
    }
  }
  return null;
}

function merge(current, patch) {
  const next = { ...current };
  for (const key of NUMERIC_FIELDS) {
    if (patch[key] !== undefined) next[key] = Number(patch[key]);
  }
  if (Array.isArray(patch.peakWindows)) next.peakWindows = patch.peakWindows;
  if (Array.isArray(patch.specialIncentives)) {
    next.specialIncentives = patch.specialIncentives;
  }
  if (Array.isArray(patch.deliverySlabsPaise)) {
    next.deliverySlabsPaise = patch.deliverySlabsPaise.map((s) => ({
      maxKm: Number(s.maxKm),
      feePaise: Math.round(Number(s.feePaise)),
    }));
  }
  if (patch.deliveryAbove9KmPaise !== undefined) {
    const d = patch.deliveryAbove9KmPaise || {};
    next.deliveryAbove9KmPaise = {
      baseFeePaise: Math.round(Number(d.baseFeePaise) || 0),
      extraPerKmPaise: Math.round(Number(d.extraPerKmPaise) || 0),
    };
  }
  next.version = (Number(current.version) || 0) + 1;
  next.effectiveFromIso = new Date().toISOString();
  return next;
}

/**
 * Applies a validated admin patch and bumps the version so every later
 * order snapshots the new rates.
 */
async function update(patch = {}) {
  const err = validate(patch);
  if (err) return err;

  const sb = getSupabase();
  if (!sb) {
    const next = merge(config, patch);
    config = next;
    return { config: { ...config, peakWindows: [...config.peakWindows] } };
  }

  const { data: row, error: rErr } = await sb
    .from('pricing_config')
    .select('config')
    .eq('id', 1)
    .maybeSingle();
  if (rErr) throw dbError(rErr, 'pricing.update.read');
  const current = row ? row.config : { ...INITIAL, peakWindows: [], specialIncentives: [] };
  const next = merge(current, patch);
  const { error } = await sb
    .from('pricing_config')
    .upsert({ id: 1, config: next, updated_at: new Date().toISOString() }, {
      onConflict: 'id',
    });
  if (error) throw dbError(error, 'pricing.update');
  const { error: aErr } = await sb
    .from('pricing_audit')
    .insert({ version: next.version, summary: 'Pricing updated' });
  if (aErr) throw dbError(aErr, 'pricing.audit');
  return { config: next };
}

function resetForTests() {
  config = { ...INITIAL, peakWindows: [], specialIncentives: [] };
}

module.exports = { get, update, resetForTests, INITIAL };
