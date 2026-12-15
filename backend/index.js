require('dotenv').config();
const express = require('express');
const helmet = require('helmet');
const cors = require('cors');
const morgan = require('morgan');

const config = require('./config/env');

const app = express();
const PORT = config.port;

// Security middleware
app.use(helmet());
app.use(cors());
// Razorpay webhook needs the raw body for signature verification.
app.use('/wallet/razorpay-webhook', express.raw({ type: '*/*' }));
app.use('/api/wallet/razorpay-webhook', express.raw({ type: '*/*' }));
app.use('/checkout/razorpay-webhook', express.raw({ type: '*/*' }));
app.use('/api/checkout/razorpay-webhook', express.raw({ type: '*/*' }));
app.use('/checkout/upi/webhook', express.raw({ type: '*/*' }));
app.use('/api/checkout/upi/webhook', express.raw({ type: '*/*' }));
app.use('/voice/webhook', express.raw({ type: '*/*' }));
app.use(express.json());
app.use(express.urlencoded({ extended: true }));

// Logging
app.use(morgan('combined'));

// Routes
const healthRoutes = require('./routes/health');
const ordersRoutes = require('./routes/orders');
const cartRoutes = require('./routes/cart');
const restaurantRoutes = require('./routes/restaurant');
const deliveryPartnerRoutes = require('./routes/deliveryPartners');
const trackingRoutes = require('./routes/tracking');
const authRoutes = require('./routes/auth');
const profileRoutes = require('./routes/profile');
const walletRoutes = require('./routes/wallet');
const addressRoutes = require('./routes/address');
const pricingRoutes = require('./routes/pricing');
const checkoutRoutes = require('./routes/checkout');
const searchRoutes = require('./routes/search');
const smartChangeRoutes = require('./routes/smartChange');
const wishlistRoutes = require('./routes/wishlist');
const reviewRoutes = require('./routes/reviews');
const orderRatingRoutes = require('./routes/orderRatings');
const supportRoutes = require('./routes/support');
const notificationRoutes = require('./routes/notifications');
const couponRoutes = require('./routes/coupons');
const dineoutRoutes = require('./routes/dineout');
const offerRoutes = require('./routes/offers');
const partnerOfferRoutes = require('./routes/partnerOffers');
const aiRoutes = require('./routes/ai');
const aiToolRoutes = require('./routes/aiTools');
const voiceRoutes = require('./routes/voice');
const assistantRoutes = require('./routes/assistant');
const errorHandler = require('./middleware/errorHandler');
const partnerAuthRoutes = require('./routes/partnerAuth');
const partnerNotificationRoutes = require('./routes/partnerNotifications');
const partnerDashboardRoutes = require('./routes/partnerDashboard');
const partnerOrdersRoutes = require('./routes/partnerOrders');
const partnerMenuRoutes = require('./routes/partnerMenu');
const partnerOpenStatusRoutes = require('./routes/partnerOpenStatus');
const partnerVerificationRoutes = require('./routes/partnerVerification');
const partnerBankChangeRoutes = require('./routes/partnerBankChange');
const partnerPayoutsRoutes = require('./routes/partnerPayouts');

app.use('/health', healthRoutes);
app.use('/orders', ordersRoutes);
app.use('/cart', cartRoutes);
app.use('/restaurants', restaurantRoutes);
app.use('/auth', authRoutes);
app.use('/profile', profileRoutes);
app.use('/wallet', walletRoutes);
app.use('/api/wallet', walletRoutes);app.use('/addresses', addressRoutes);
app.use('/pricing', pricingRoutes);
app.use('/checkout/upi', require('./routes/upiPayment'));
app.use('/api/checkout/upi', require('./routes/upiPayment'));
app.use('/checkout', checkoutRoutes);
app.use('/search', searchRoutes);
app.use('/smart-change', smartChangeRoutes);
app.use('/wishlist', wishlistRoutes);
app.use('/reviews', reviewRoutes);
app.use('/order-ratings', orderRatingRoutes);
app.use('/support', supportRoutes);
app.use('/notifications', notificationRoutes);
app.use('/coupons', couponRoutes);
app.use('/dineout', dineoutRoutes);
app.use('/offers', offerRoutes);
app.use('/ai', aiRoutes);
app.use('/ai', aiToolRoutes);
app.use('/voice', voiceRoutes);
app.use('/assistant', assistantRoutes);
// Restaurant Partner App auth (additive; existing customer auth untouched)
app.use('/partner/v1/auth', partnerAuthRoutes);
app.use('/partner/v1/offers', partnerOfferRoutes);
app.use('/partner/v1/notifications', partnerNotificationRoutes);
app.use('/partner/v1', partnerDashboardRoutes);
app.use('/partner/v1/orders', partnerOrdersRoutes);
app.use('/partner/v1/menu', partnerMenuRoutes);
app.use('/partner/v1/restaurant', partnerOpenStatusRoutes);
app.use('/partner/v1', partnerVerificationRoutes);
app.use('/partner/v1', partnerBankChangeRoutes);
app.use('/partner/v1', partnerPayoutsRoutes);
// order tracking endpoints — orders/:id/tracking, messages, instructions, assignment
app.use('/', trackingRoutes);
app.use('/delivery-partners', deliveryPartnerRoutes);

// 404 handler
app.use((req, res) => {
  res.status(404).json({ error: 'Not found' });
});

// Centralized error handler (must be last)
app.use(errorHandler);

const { supabaseEnabled } = require('./config/supabase');

// Listen only when run directly (tests import `app` on an ephemeral port).
if (require.main === module) {
  app.listen(PORT, () => {
    console.log(`OXRO backend running on port ${PORT}`);
    console.log(`Supabase persistence: ${supabaseEnabled() ? 'ENABLED' : 'DISABLED (in-memory fallback)'}`);
  });
}

module.exports = app;


