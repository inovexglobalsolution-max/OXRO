'use strict';

const express = require('express');
const router = express.Router();
const ctrl = require('../controllers/offerController');
const { partnerAuth } = require('../utils/partnerAuth');

router.use(partnerAuth);
router.get('/', ctrl.listPartnerOffers);
router.post('/', ctrl.createPartnerOffer);
router.patch('/:id', ctrl.updatePartnerOffer);

module.exports = router;
