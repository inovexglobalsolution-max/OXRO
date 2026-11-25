'use strict';

const { getSupabase } = require('../config/supabase');

const BUCKET = 'delivery-instructions';
const MAX_AUDIO_BYTES = 2 * 1024 * 1024;
const SIGNED_URL_SECONDS = 60 * 60;

// In-memory fallback for tests — the same shape as the Supabase object path.
const localObjects = new Map();

function validateAudio(audio) {
  if (!audio || typeof audio !== 'object') {
    return { error: 'audio data is required', code: 400 };
  }
  const { base64, mime } = audio;
  if (typeof base64 !== 'string' || !base64.trim()) {
    return { error: 'audio data is required', code: 400 };
  }
  if (!/^[A-Za-z0-9+/=\r\n]+$/.test(base64)) {
    return { error: 'audio data is invalid', code: 400 };
  }
  const buffer = Buffer.from(base64, 'base64');
  if (!buffer.length) return { error: 'audio data is empty', code: 400 };
  if (buffer.length > MAX_AUDIO_BYTES) {
    return { error: 'audio is too large (2 MB max)', code: 413 };
  }
  const contentType = typeof mime === 'string' && mime.startsWith('audio/')
    ? mime
    : 'audio/mp4';
  return { buffer, contentType };
}

async function upload(orderId, audio) {
  const checked = validateAudio(audio);
  if (checked.error) return checked;
  const path = `orders/${orderId}/${Date.now()}-${Math.random()
    .toString(36)
    .slice(2, 8)}.m4a`;
  const sb = getSupabase();
  if (!sb) {
    localObjects.set(path, checked.buffer);
    return { path };
  }
  const { error } = await sb.storage
    .from(BUCKET)
    .upload(path, checked.buffer, {
      contentType: checked.contentType,
      upsert: false,
    });
  if (error) {
    return { error: `Audio upload failed: ${error.message}`, code: 502 };
  }
  return { path };
}

async function signedUrl(path) {
  if (!path) return null;
  const sb = getSupabase();
  if (!sb) {
    return localObjects.has(path) ? `memory://${encodeURIComponent(path)}` : null;
  }
  try {
    const { data, error } = await sb.storage
      .from(BUCKET)
      .createSignedUrl(path, SIGNED_URL_SECONDS);
    if (error || !data) return null;
    return data.signedUrl || null;
  } catch (_) {
    return null;
  }
}

async function remove(path) {
  if (!path) return;
  localObjects.delete(path);
  const sb = getSupabase();
  if (!sb) return;
  try {
    await sb.storage.from(BUCKET).remove([path]);
  } catch (_) {}
}

function resetForTests() {
  localObjects.clear();
}

module.exports = {
  BUCKET,
  upload,
  signedUrl,
  remove,
  resetForTests,
};
