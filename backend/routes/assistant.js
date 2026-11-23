'use strict';

const express = require('express');
const router = express.Router();
const ctrl = require('../controllers/assistantController');

router.post('/chat', ctrl.chat);
router.post('/recommend', ctrl.recommend);
router.post('/logout', ctrl.logout);

module.exports = router;
