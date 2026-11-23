'use strict';

const aiService = require('../services/aiService');

const aiController = {
  chat: async (req, res, next) => {
    try {
      const body = req.body || {};
      const reply = await aiService.chat(body.messages);
      res.json({ reply });
    } catch (err) {
      if (err && err.code && err.status) {
        return res
          .status(err.status)
          .json({ error: { code: err.code, message: err.message } });
      }
      next(err);
    }
  },
};

module.exports = aiController;
