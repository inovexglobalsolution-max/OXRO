# AGENTS.md — OXRO (Flutter food delivery)

## Reply style
- Reply in **Tanglish** (Tamil + English mix). Keep it short and fast — user says "make it fast bro".

## Workflow (run after EVERY task, in order)
1. `flutter analyze` — must be **0 issues** (warnings count as failures).
2. `dart format <touched files>` — keep formatting clean.
3. `flutter test` — full suite must be **All tests passed**.
- Loop until all three are green before saying the task is done.

## Rules
- **Don't assume or start work without explicit instruction.** If user shares image/files without saying what to do — ASK first, never jump into unrequested work.
- **Tests at HEAD are the spec.** When uncommitted WIP breaks a HEAD test, fix `lib/` — don't edit tests (exception: only when the test itself is wrong and that's confirmed).
- Never commit unless explicitly asked.

## Stack
- Flutter/Dart, Material, feature-first layout under `lib/features/*` (home, bag, checkout, orders, restaurant…).
- Shared data helpers in `lib/app/` (e.g. `app/data/delivery_schedule.dart`).
- Tests in `test/*_test.dart`, pump `MaterialApp(home: …)`, use `ValueKey(...)` + `find.byKey` heavily.

## Gotchas (learned the hard way)
- Schedule chip labels: `DeliverySlot.chipLabel => '$dayLabel · $slot'` (middle dot `·`, en-dash `–` in slots). Tests match this exact format — use `chipLabel`, never `'$day • $time'`.
- `MediaQuery.disableAnimationsOf(context)` is the API (not `MediaQuery.disableAnimations`).
- Cuisine strip lives in `food_home_tab.dart` `_categoryRail`: fixed **horizontal-scroll** rail — offers box `home_offer_selector` (swaps **BEST OFFERS ↔ UNDER ₹250** every 2s — one rounded orange box, both faces identical except text; taps route to offers listing or budget listing `maxCostForTwo:250` respectively), cuisine tiles `food_cuisine_*`, then `home_see_all`. Rail sits below the fold at small window sizes — tests must drag `home_scroll` up to reveal (below the fold), tiles are built lazily.
- Home floating cart bar (`_CartBar` in `home_screen.dart`) is wired to the shell Stack (visible unless tab 2 = Bag), `VIEW CART` opens Bag tab. Pushed screens use `FloatingCartBar` (`app/widgets/floating_cart_bar.dart`).
- Bottom nav is **5-item** `oxro_bottom_nav.dart`: `nav_home`, `nav_favorite`, raised `nav_cart` (`nav_cart_button`, 58px), `nav_dining`, `nav_chat`; no `nav_delivery`/`nav_under250`/`nav_account`. Cart badge = `BagBadge` keys `bag_badge_$n` + `bag_badge_count`. `handleShopNav` maps 2→Bag, 3→Dineout, else→Home.
- **Premium-first banners** (`home_data.dart`): slide 0 = FREE DELIVERY premium card (`food_banner_0` / `premium_banner_card_0`, no CTA — full-card tap → PremiumScreen); CTA banners (`banner_cta_$i`) come after it.
- Veg toggle (`home_veg_mode`) cycles **directly**: Default → Veg → Non-Veg → Default (no sheet). `veg_mode_sheet.dart` was deleted.
- `_OfferSelector` swaps **BEST OFFERS ↔ UNDER ₹250 every 2s** (`Timer.periodic`, `AnimatedSwitcher` fade/scale, one rounded box, both faces identical). Tests pin a face via `OfferSelectorTestHook.frozenFace = true` (BEST OFFERS) / `false` (UNDER ₹250) and must `addTearDown(... = null)` — heavy fake-async timers otherwise make taps non-deterministic. Under reduce-motion (`MediaQuery.disableAnimationsOf`) the box freezes on BEST OFFERS and always opens the offers listing.
- Bag per-line schedule chip: `_LineScheduleChip(line: line)` inside `_BagLineCard`, gated by `p.restaurantId != null`. Empty-bag guards: never call `store.lines.first` in build — StateError crashes tests.
- Active test order fixture `OXRO123457` has status `OrderStatus.shipped`.
- **Collapsible bill rows:** both bags (`bag_bill_toggle` in `BagBillCard`) and checkout (`checkout_bill_toggle` in `_summaryCard`) start **collapsed** (`_open`/`_billOpen = false`) and expand via `AnimatedSize(220ms)`. Any test asserting bill row text (`Small cart fee`, `Platform fee`, `GST (govt. taxes)`, `Delivery partner fee`, tips…) must tap the toggle first — use the `_expandBill(tester)` helper in `checkout_test.dart` / `pricing_test.dart`. Header (`Bill Summary` + item pill) and the **To pay** footer always stay visible.
- Premium cream cards: `OxroColors.premiumCream` bg + `premiumChampagne` border + gold pulse — see `_restaurantDetailsCard` (tracking) for the `_ambient` shadow-breathing pattern; always gate with `MediaQuery.disableAnimationsOf(context)` (reduce → static `pulse = 0.5`).
- **Dineout bookings are free & instant** (₹7 fee retired): `dineout_book` → `ReservationService.create` (`features/dineout/data/reservation.dart`, server `POST /dineout/bookings` when `CustomerIdentity.networkEnabled`, else local `ReservationStore` SharedPreferences + 2s persist timeout — needed under FLUTTER_TEST where the prefs channel never answers; `BookingRepo.create` parses `{booking:{id}}` and the server id is used when present; failure → status `pending`) → `ReservationSuccessScreen` full-screen celebration (gold tick, rings, confetti; pushAndRemoveUntil keeps only the base route; **1.5s entrance** — tests must settle ≥6×300ms before tapping CTAs) → `reservation_view_track` → `ReservationTrackingScreen` (burgundy header + status pill `CONFIRMED`/`CONFIRMING`/`CANCELLED`, cream card, 3-step timeline `Request sent → Restaurant confirming → Table ready`, Get-directions CTA, red outlined **Cancel reservation** button `reservation_cancel` + confirm dialog `reservation_cancel_go`/`reservation_cancel_keep`). No dineout payment screens exist anymore (`reservation_payment*` deleted). Tests: `test/reservation_test.dart`; detail-screen CTA `dineout_book`.
- **My reservations (Dineout):** header pill `dineout_my_bookings` (champagne, receipt icon + optional text when width≥380 + count badge `dineout_bookings_count` = non-cancelled count) pushes `ReservationsScreen` (`reservations_list`, rows `reservation_item_$id`, status pill per row, CANCELLED rows greyed with red `CANCELLED`, red outlined Cancel chip `reservation_list_cancel_$id`). `ReservationTrackingScreen` listens to `ReservationStore` live. `oxro_bottom_nav.dart` dining item uses `ListenableBuilder` + `_NavItem(badge:)` (`dining_badge_count` white pill). Cancel endpoint: `POST /dineout/bookings/:id/cancel` (scoped `customer_id`, idempotent `duplicate:true`, 404 `booking_not_found`).
- **ReservationStore splash hydrate:** `splash_screen.dart` calls `cap(ReservationStore.instance.load())` — local prefs always, plus server hydration via `BookingRepo.list()` when `CustomerIdentity.networkEnabled` (server wins on id match, newest first, top-20). Restaurant name/area/image is resolved from `DineoutRepo.byId` client-side (server rows store only `restaurantId`).
- Wallet screen title is **"OXRO Money"** (renamed from "OXRO Wallet" — header + profile menu label + `wallet_test.dart` expects).
- Email OTP is backend-proxied Supabase Auth: Flutter → `POST /auth/send-otp` / `/auth/verify-otp` → Supabase `signInWithOtp` / `verifyOtp` (Resend SMTP `smtp.resend.com:465` configured via `node db/configure-auth-email.js --apply`; sender `info@oxro.in` — domain `oxro.in` verified in Resend). Under `FLUTTER_TEST` (`CustomerIdentity.networkEnabled == false`) both repo calls are no-ops — tests keep the demo "any 6 digits" behavior. No Supabase keys in Flutter.
- **Direct UPI intent (checkout, wallet top-up, dineout ₹7):** Android hands `upi://pay?pa=<OXRO_MERCHANT_VPA>&am=<₹2dp>&cu=INR...` straight to the chosen app via `android_intent_plus` (`lib/features/checkout/data/upi_intent.dart`, package map `gpay/phonepe/paytm/whatsapp`; `any` → chooser intent). A picked UPI app (gpay/phonepe/paytm/whatsapp/any) **always opens that app directly** — Razorpay is only the fallback when the launch itself fails. VPA comes from `GET /checkout/gateway` (`OXRO_MERCHANT_VPA` in `backend/.env`); when it's empty/unreachable the code falls back to `oxro@okaxis` (so direct intent still works). Cards/NetBanking/UPI-ID selection carries no `upiApp` ⇒ straight to Razorpay. Payment ≠ verified (fire-and-forget): after launch, `upi_paid_sheet.dart` asks "I've paid" + optional UTR (`upi_utr`); Cancel keeps the bag. Orders ride `paymentMethod:'upi'` with `upiUtr` inside `bill` jsonb; wallet top-up and dineout ₹7 are NEVER auto-credited/confirmed — they return `pending_verification` (dineout books via `POST /dineout/bookings/confirm-intent`, status `pending_verification` — team verifies UTR then confirms). Tests: `debugForceUpiIntent`/`debugLaunchFails`/`debugLastUpiUri` on `PaymentGateway.instance`, `GatewayConfigStore.setForTests(vpa)`. New plugin: `android_intent_plus ^6.1.0` (device QA needed — no GPay on emulator).

## Env / secrets
- Backend secrets live in `backend/.env` (gitignored). Names: `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, `SUPABASE_SECRET_KEY`, `SUPABASE_ACCESS_TOKEN`.
- Flutter build-time config lives in `env/dev.json` (gitignored): `API_BASE_URL`, `SUPABASE_URL`, `SUPABASE_ANON_KEY`. Run `flutter run --dart-define-from-file=env/dev.json`.
- `sb_secret_...` / `service_role` is **backend-only** — never in Flutter, tests, memory files, or commits. Values never go in this file.

## Supabase (database)
- Schema: `backend/db/schema.sql` — 19 tables + indexes + RLS (deny-all for anon; backend secret key only) + seeds. Idempotent (safe to re-run).
- Scripts (read token from `backend/.env`): `node db/run-schema.js` (apply schema via Management API), `node db/verify-schema.js` (tables/RLS/seed counts), `node db/smoke.js` (27-step E2E: API → Supabase rows → read back).
- Backend stores are Supabase-backed with in-memory fallback; **tests force in-memory** via `SUPABASE_URL=''` + `SUPABASE_SECRET_KEY=''` at the top of `test/*.test.js` (dotenv won't override). Keep that gate when adding test files.
- Flutter never talks to Supabase directly; all sync is Flutter → Express → Supabase, gated by `CustomerIdentity.networkEnabled` (off under `FLUTTER_TEST`).
