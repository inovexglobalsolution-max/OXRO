'use strict';

const { safeEqual } = require('./webhookAuth');

function aiToolAuth(req, res, next) {
  const expected = process.env.OXRO_AI_TOOL_KEY || '';
  if (!expected) {
    return res.status(503).json({ error: 'AI tools are not configured', code: 'ai_tools_not_configured' });
  }
  const provided = String((req.headers && req.headers['x-oxro-ai-key']) || '');
  if (!provided || !safeEqual(expected, provided)) {
    return res.status(401).json({ error: 'Unauthorized', code: 'invalid_ai_tool_key' });
  }
  next();
}

module.exports = { aiToolAuth };
