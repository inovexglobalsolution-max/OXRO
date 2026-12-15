'use strict';

const express = require('express');
const router = express.Router();
const { partnerAuth } = require('../utils/partnerAuth');
const store = require('../services/partnerVerificationStore');
const docs = require('../services/partnerDocumentStore');

function isPlainObject(value) {
  return Boolean(value) && typeof value === 'object' && !Array.isArray(value);
}

function safeEqual(expected, provided) {
  if (typeof expected !== 'string' || typeof provided !== 'string') return false;
  const a = Buffer.from(expected);
  const b = Buffer.from(provided);
  if (a.length !== b.length) return false;
  try { return require('crypto').timingSafeEqual(a, b); } catch (_) { return false; }
}

function sanitizeDraft(draft) {
  const d = isPlainObject(draft) ? draft : {};
  // Strip any embedded base64/docs to keep payload small; documents stored separately.
  const copy = JSON.parse(JSON.stringify(d));
  if (isPlainObject(copy.documents)) {
    for (const [k, v] of Object.entries(copy.documents)) {
      if (isPlainObject(v)) {
        delete v.base64;
        delete v.bytes;
      }
      copy.documents[k] = v;
    }
  }
  return copy;
}

router.use(partnerAuth);

router.get('/verification', async (req, res) => {
  try {
    const row = await store.get((req.partner.partnerId || req.partner.sub));
    if (!row) return res.json({ submission: null, status: 'notSubmitted' });
    return res.json({ submission: store.publicSubmission(row) });
  } catch (e) {
    console.error('[PARTNER_VERIFICATION] get error:', e);
    return res.status(500).json({ error: 'Internal server error' });
  }
});

router.post('/verification', async (req, res) => {
  try {
    const draft = sanitizeDraft(req.body && req.body.draft);
    const documents = req.body && req.body.documents;
    if (!isPlainObject(documents) || !Object.keys(documents).length) {
      return res.status(400).json({ error: 'documents are required' });
    }
    const uploaded = await docs.uploadAll((req.partner.partnerId || req.partner.sub), documents);
    if (uploaded.error) return res.status(uploaded.code || 400).json({ error: uploaded.error });

    // Store upload metadata in payload (not base64).
    draft.uploadedDocuments = uploaded.uploaded;

    const row = await store.upsert((req.partner.partnerId || req.partner.sub), {
      payload: draft,
      status: 'pending',
      submittedAt: new Date().toISOString(),
    });
    return res.status(201).json({ submission: store.publicSubmission(row) });
  } catch (e) {
    console.error('[PARTNER_VERIFICATION] submit error:', e);
    return res.status(500).json({ error: 'Internal server error' });
  }
});

// Admin status update (existing ADMIN_API_KEY convention; see voiceController.adminCalls)
router.patch('/verification/status', async (req, res) => {
  try {
    const expected = process.env.ADMIN_API_KEY || '';
    if (!expected) return res.status(503).json({ error: 'Admin review is not configured', code: 'admin_not_configured' });
    const provided = String(req.headers['x-admin-key'] || '');
    if (!provided || !safeEqual(expected, provided)) return res.status(401).json({ error: 'Unauthorized', code: 'invalid_admin_key' });

    const partnerId = String((req.body && req.body.partnerId) || req.query.partnerId || '').trim();
    const status = String((req.body && req.body.status) || '').trim();
    const reviewNotes = req.body && req.body.reviewNotes;
    if (!partnerId) return res.status(400).json({ error: 'partnerId is required' });
    if (!store.STATUSES.has(status)) return res.status(400).json({ error: 'Invalid status' });

    const row = await store.updateStatus(partnerId, { status, reviewNotes });
    if (!row) return res.status(404).json({ error: 'Verification not found' });
    return res.json({ submission: store.publicSubmission(row) });
  } catch (e) {
    console.error('[PARTNER_VERIFICATION] status error:', e);
    return res.status(500).json({ error: 'Internal server error' });
  }
});

module.exports = router;
