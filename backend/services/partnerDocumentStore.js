'use strict';

const { getSupabase } = require('../config/supabase');

const BUCKET = 'partner-documents';
const MAX_DOC_BYTES = 5 * 1024 * 1024;
const MAX_TOTAL_BYTES = 25 * 1024 * 1024;
const ALLOWED = new Set(['application/pdf', 'image/jpeg', 'image/jpg', 'image/png']);
const localObjects = new Map();

function cleanKey(key) {
  return String(key || '').replace(/[^a-zA-Z0-9_-]/g, '').slice(0, 64) || 'doc';
}

function extFor(mime, name) {
  const n = String(name || '').toLowerCase();
  if (n.endsWith('.pdf')) return 'pdf';
  if (n.endsWith('.png')) return 'png';
  if (n.endsWith('.jpg') || n.endsWith('.jpeg')) return 'jpg';
  if (mime === 'application/pdf') return 'pdf';
  if (mime === 'image/png') return 'png';
  return 'jpg';
}

function validateDoc(key, doc) {
  if (!doc || typeof doc !== 'object') return { error: `${key}: document is required`, code: 400 };
  const base64 = typeof doc.base64 === 'string' ? doc.base64.replace(/\s+/g, '') : '';
  if (!base64) return { error: `${key}: file data is required`, code: 400 };
  if (!/^[A-Za-z0-9+/=]+$/.test(base64)) return { error: `${key}: file data is invalid`, code: 400 };
  const buffer = Buffer.from(base64, 'base64');
  if (!buffer.length) return { error: `${key}: file is empty`, code: 400 };
  if (buffer.length > MAX_DOC_BYTES) return { error: `${key}: file too large (5 MB max)`, code: 413 };
  const mime = String(doc.mime || '').toLowerCase().trim() || 'application/octet-stream';
  if (!ALLOWED.has(mime)) return { error: `${key}: unsupported file type`, code: 400 };
  const fileName = String(doc.fileName || `${key}.${extFor(mime, '')}`).slice(0, 160);
  return { buffer, mime, fileName, key: cleanKey(key) };
}

async function uploadAll(partnerId, documents) {
  if (!documents || typeof documents !== 'object' || Array.isArray(documents)) {
    return { error: 'documents must be an object', code: 400 };
  }
  const entries = Object.entries(documents);
  if (!entries.length) return { error: 'At least one document is required', code: 400 };
  let total = 0;
  const checked = [];
  for (const [key, doc] of entries) {
    const v = validateDoc(key, doc);
    if (v.error) return v;
    total += v.buffer.length;
    if (total > MAX_TOTAL_BYTES) return { error: 'Total upload size is too large (25 MB max)', code: 413 };
    checked.push(v);
  }
  const sb = getSupabase ? getSupabase() : null;
  const uploaded = {};
  for (const item of checked) {
    const path = `partners/${partnerId}/${item.key}-${Date.now()}-${Math.random().toString(36).slice(2, 8)}.${extFor(item.mime, item.fileName)}`;
    if (!sb) {
      localObjects.set(path, item.buffer);
    } else {
      const { error } = await sb.storage.from(BUCKET).upload(path, item.buffer, { contentType: item.mime, upsert: false });
      if (error) return { error: `Document upload failed: ${error.message}`, code: 502 };
    }
    uploaded[item.key] = { fileName: item.fileName, mime: item.mime, path, sizeBytes: item.buffer.length };
  }
  return { uploaded };
}

function resetForTests() { localObjects.clear(); }

module.exports = { uploadAll, validateDoc, resetForTests, MAX_DOC_BYTES, MAX_TOTAL_BYTES };
