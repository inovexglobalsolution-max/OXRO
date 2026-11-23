'use strict';

const chatbot = require('../services/chatbotService');
const aiService = require('../services/aiService');
const CUSTOMER_ID_RE = /^[A-Za-z0-9._:-]{1,128}$/;

function resolveCustomerId(req, res) {
  const id = req.body && req.body.customerId ? String(req.body.customerId) : '';
  if (!CUSTOMER_ID_RE.test(id)) {
    res.status(400).json({ error: 'invalid_customer_id' });
    return null;
  }
  return id;
}

const assistantController = {
  chat: async (req, res) => {
    const customerId = resolveCustomerId(req, res);
    if (!customerId) return;
    const message = String((req.body && req.body.message) || '').slice(0, 2000);
    if (!message.trim()) return res.status(400).json({ error: 'message_required' });
    if (!chatbot.configured()) {
      try {
        const reply = await aiService.chat([{ role: 'user', content: message }]);
        return res.json({ reply, status: 'success' });
      } catch (err) {
        return res.status(err.status || 503).json({ error: err.code || 'ai_not_configured' });
      }
    }
    try {
      const data = await chatbot.chat(customerId, message);
      res.json(data);
    } catch (err) {
      if (err.status === 429) return res.status(429).json({ error: 'assistant_busy' });
      res.status(err.status || 502).json({ error: err.code || 'assistant_unavailable' });
    }
  },
  recommend: async (req, res) => {
    const customerId = resolveCustomerId(req, res);
    if (!customerId) return;
    const message = String((req.body && req.body.message) || '').slice(0, 2000);
    if (!message.trim()) return res.status(400).json({ error: 'message_required' });
    try {
      const data = await chatbot.recommend(customerId, message);
      res.json(data);
    } catch (err) {
      res.status(err.status || 502).json({ error: err.code || 'assistant_unavailable' });
    }
  },
  logout: async (req, res) => {
    const customerId = resolveCustomerId(req, res);
    if (!customerId) return;
    try {
      await chatbot.endSession(customerId);
    } catch (err) {
      // treat as ended
    }
    res.json({ ok: true });
  },
};

module.exports = assistantController;
