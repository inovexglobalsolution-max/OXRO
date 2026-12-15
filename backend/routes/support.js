'use strict';

const express = require('express');
const router = express.Router();
const ctrl = require('../controllers/supportController');

router.get('/tickets', ctrl.list);
router.post('/tickets', ctrl.create);
router.patch('/tickets/:id', ctrl.update);
router.get('/faqs', ctrl.faqs);
router.get('/config', ctrl.config);

module.exports = router;
