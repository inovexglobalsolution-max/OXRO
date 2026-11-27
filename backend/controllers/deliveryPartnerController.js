'use strict';

const dpStore = require('../services/deliveryPartnerStore');
const orderStore = require('../services/orderStore');
const messages = require('../services/orderMessages');
const deliveryAudioStore = require('../services/deliveryAudioStore');
const { safeId, nowIso } = require('../utils/ids');
const { customerIdFrom } = require('../utils/request');

const EARTH_RADIUS_KM = 6371;
const AVG_SPEED_KMH = 22; // realistic city scooter average

function toRad(deg) {
  return (deg * Math.PI) / 180;
}

function haversineKm(a, b) {
  const dLat = toRad(b.latitude - a.latitude);
  const dLng = toRad(b.longitude - a.longitude);
  const s =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(toRad(a.latitude)) * Math.cos(toRad(b.latitude)) * Math.sin(dLng / 2) ** 2;
  return 2 * EARTH_RADIUS_KM * Math.asin(Math.min(1, Math.sqrt(s)));
}

function snapshotCoords(order) {
  const snap = order && order.deliveryAddressSnapshot;
  if (snap && Number.isFinite(snap.latitude) && Number.isFinite(snap.longitude)) {
    return { latitude: snap.latitude, longitude: snap.longitude };
  }
  // Fallback: store coords on the address if migrated to the order directly.
  if (order && Number.isFinite(order.latitude) && Number.isFinite(order.longitude)) {
    return { latitude: order.latitude, longitude: order.longitude };
  }
  return null;
}

function asBool(value) {
  return value === true || value === 'true';
}

function summaryFrom(details) {
  const parts = [];
  if (details.record_audio) parts.push('Voice instruction');
  if (details.leave_at_door) parts.push('Leave at Door');
  if (details.leave_with_guard) parts.push('Leave with Guard');
  if (details.dont_ring_bell) parts.push("Don't Ring Bell");
  if (details.beware_of_dog) parts.push('Beware of Dog');
  if (details.avoid_calling) parts.push('Avoid Calling');
  if (details.call_on_arrival) parts.push('Call on Arrival');
  if (details.custom_instruction) parts.push(details.custom_instruction);
  return parts.join(', ');
}

function sanitizeInstructions(raw) {
  if (!raw || typeof raw !== 'object') {
    return { error: 'delivery instructions must be an object' };
  }
  const leaveAtDoor = asBool(raw.leave_at_door);
  const leaveWithGuard = asBool(raw.leave_with_guard);
  if (leaveAtDoor && leaveWithGuard) {
    return {
      error: 'Leave at Door and Leave with Guard cannot both be selected',
    };
  }
  const custom =
    typeof raw.custom_instruction === 'string'
      ? raw.custom_instruction.trim().slice(0, 300)
      : '';
  const duration = Number(raw.audio_duration_ms);
  return {
    value: {
      record_audio: asBool(raw.record_audio),
      audio_url: null,
      audio_duration_ms:
        Number.isFinite(duration) && duration >= 0
          ? Math.min(Math.round(duration), 600000)
          : null,
      leave_at_door: leaveAtDoor,
      leave_with_guard: leaveWithGuard,
      dont_ring_bell: asBool(raw.dont_ring_bell),
      beware_of_dog: asBool(raw.beware_of_dog),
      avoid_calling: asBool(raw.avoid_calling),
      call_on_arrival: asBool(raw.call_on_arrival),
      custom_instruction: custom || null,
      updated_at: nowIso(),
    },
  };
}

function etaMinutes(status, restaurantEtaMinutes, distanceKm) {
  if (status === 'delivered' || status === 'cancelled') return 0;
  if (status === 'outForDelivery' && distanceKm != null) {
    return Math.max(1, Math.round((distanceKm / AVG_SPEED_KMH) * 60));
  }
  return restaurantEtaMinutes || 30;
}

const deliveryPartnerController = {
  list: async (req, res) => {
    const partners = await dpStore.listPartners();
    res.json({ partners });
  },

  location: {
    upsert: async (req, res) => {
      const partnerId = req.params.id;
      const out = await dpStore.upsertLocation(partnerId, req.body || {});
      if (out.error) return res.status(out.code || 400).json({ error: out.error });
      res.json({ location: out.location });
    },
    get: async (req, res) => {
      const loc = await dpStore.getLocation(req.params.id);
      if (!loc) return res.status(404).json({ error: 'Location not available' });
      res.json({ location: loc });
    },
  },

  assignment: {
    assign: async (req, res) => {
      const orderId = safeId(req.params.id, 'OXRO');
      const partnerId = String((req.body && req.body.partnerId) || '').trim();
      if (!partnerId) return res.status(400).json({ error: 'partnerId is required' });
      const out = await dpStore.assignOrder(orderId, partnerId);
      if (out.error) return res.status(out.code || 400).json({ error: out.error });
      res.json({ assignment: out.assignment });
    },
    pickup: async (req, res) => {
      const out = await dpStore.markPickedUp(req.params.id);
      if (out.error) return res.status(out.code || 400).json({ error: out.error });
      res.json({ assignment: out.assignment });
    },
    delivered: async (req, res) => {
      const out = await dpStore.markDelivered(req.params.id);
      if (out.error) return res.status(out.code || 400).json({ error: out.error });
      res.json({ assignment: out.assignment });
    },
  },

  tracking: async (req, res) => {
    const orderId = safeId(req.params.id, 'OXRO');
    const order = await orderStore.get(orderId);
    if (!order) return res.status(404).json({ error: 'Order not found' });
    const { assignment, partner, location } = await dpStore.tracking(orderId);
    const customerCoords = snapshotCoords(order);
    const distanceKm =
      location && customerCoords
        ? haversineKm(
            { latitude: location.latitude, longitude: location.longitude },
            customerCoords,
          )
        : null;
    const restaurantEta = 30; // until restaurants expose live ETA
    const eta = etaMinutes(order.status, restaurantEta, distanceKm);
    const stored = order.deliveryInstructions;
    let details = null;
    if (stored && typeof stored === 'object') {
      details = { ...stored };
      details.audio_url = await deliveryAudioStore.signedUrl(stored.audio_path);
      delete details.audio_path;
    }
    res.json({
      orderId: order.id,
      status: order.status,
      estimatedArrivalMinutes: eta,
      etaLabel: eta <= 0 ? 'Arriving now' : `${eta} min`,
      partner: partner
        ? {
            id: partner.id,
            name: partner.name,
            phone: partner.phone || null,
            photoUrl: partner.photoUrl || null,
            rating: partner.rating,
            completedDeliveries: partner.completedDeliveries,
            vehicleType: partner.vehicleType,
            vehicleNumber: partner.vehicleNumber,
            verified: partner.verified,
          }
        : null,
      partnerLocation: location,
      assignedAt: assignment ? assignment.assignedAt : null,
      pickedUpAt: assignment ? assignment.pickedUpAt : null,
      deliveredAt: assignment ? assignment.deliveredAt : null,
      deliveryInstructions: order.instructions || null,
      deliveryInstructionDetails: details,
      customerCoordinates: customerCoords,
      restaurant: {
        id: order.restaurantId || null,
        name: order.restaurantName || null,
      },
      cutleryOptIn: order.cutleryOptIn ?? null,
      // No service currently advertises the on-time guarantee — never claim it.
      guarantee: { eligible: false, text: null },
    });
  },

  messages: {
    list: async (req, res) => {
      const orderId = safeId(req.params.id, 'OXRO');
      const list = await messages.list(orderId);
      if (list.error) {
        return res.status(list.code || 502).json({ error: list.error });
      }
      res.json({ messages: list.messages });
    },
    send: async (req, res) => {
      const orderId = safeId(req.params.id, 'OXRO');
      const body = String((req.body && req.body.body) || '').trim();
      if (!body) return res.status(400).json({ error: 'body is required' });
      if (body.length > 1000) return res.status(400).json({ error: 'body too long' });
      const senderRole = String((req.body && req.body.senderRole) || 'customer');
      if (!['customer', 'partner'].includes(senderRole)) {
        return res.status(400).json({ error: 'senderRole must be customer or partner' });
      }
      const out = await messages.send(orderId, senderRole, body);
      if (out.error) return res.status(out.code || 502).json({ error: out.error });
      res.status(201).json({ message: out.message });
    },
  },

  deliveryInstructions: async (req, res) => {
    const orderId = safeId(req.params.id, 'OXRO');
    const order = await orderStore.get(orderId);
    if (!order) return res.status(404).json({ error: 'Order not found' });
    if (['delivered', 'cancelled'].includes(order.status)) {
      return res
        .status(409)
        .json({ error: 'Instructions can no longer be changed for this order' });
    }
    const body = req.body || {};
    const supplied =
      typeof body.customerId === 'string' && body.customerId.trim().length > 0;
    const claimed = customerIdFrom(req);
    if (supplied && order.customerId && order.customerId !== claimed) {
      return res.status(403).json({ error: 'Not your order' });
    }

    // Legacy text-only callers keep working unchanged.
    if (!body.deliveryInstructions || typeof body.deliveryInstructions !== 'object') {
      const text = String(body.instructions || '').trim();
      const updated = await orderStore.update(orderId, {
        instructions: text || null,
      });
      if (updated && updated.error) {
        return res.status(updated.code || 500).json({ error: updated.error });
      }
      return res.json({ instructions: text || null });
    }

    const parsed = sanitizeInstructions(body.deliveryInstructions);
    if (parsed.error) return res.status(400).json({ error: parsed.error });
    const details = parsed.value;
    const previous = order.deliveryInstructions;

    if (details.record_audio && body.audio) {
      const uploaded = await deliveryAudioStore.upload(orderId, body.audio);
      if (uploaded.error) {
        return res.status(uploaded.code || 502).json({ error: uploaded.error });
      }
      details.audio_path = uploaded.path;
      const duration = Number(body.audio.durationMs);
      if (Number.isFinite(duration) && duration >= 0) {
        details.audio_duration_ms = Math.min(Math.round(duration), 600000);
      }
    } else if (details.record_audio && previous && previous.audio_path) {
      details.audio_path = previous.audio_path;
    } else {
      if (previous && previous.audio_path) {
        await deliveryAudioStore.remove(previous.audio_path);
      }
      details.audio_path = null;
      details.audio_duration_ms = null;
    }
    details.updated_at = nowIso();

    const summary = summaryFrom(details);
    const updated = await orderStore.update(orderId, {
      deliveryInstructions: details,
      instructions: summary,
    });
    if (updated && updated.error) {
      if (details.audio_path) await deliveryAudioStore.remove(details.audio_path);
      return res.status(updated.code || 500).json({ error: updated.error });
    }
    res.json({
      instructions: summary,
      deliveryInstructions: { ...details, audio_url: null },
    });
  },
};

module.exports = deliveryPartnerController;
