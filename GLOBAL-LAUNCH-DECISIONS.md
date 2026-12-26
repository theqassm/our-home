# Global launch decisions and implementation checklist

Approved product direction (2026-12-27)

## Confirmed decisions
- Notifications: all important household activity; live in-app updates, short-lived toast/pop-up, persistent unread count, notification history, and optional device push where supported and permission is granted.
- Homepage: priority order (urgent/overdue, today, money, partner/love notes, included extras). Life Journey and milestones belong on their own page, not the homepage.
- Extras: keep extras accessible from the homepage; included features are available, while unavailable features appear as locked upgrade cards. Enforce entitlements in the database/RLS and server functions, not only by hiding UI.
- Languages at initial localisation: English, Malay, Arabic, and Chinese. Add a language selector and use proper RTL layout for Arabic. Translation must cover app UI, landing page, validation, and notification text.
- Currency: suggest a default from locale/country, allow manual selection, store original transaction currency and amount, and only convert summaries using a timestamped exchange rate. Never overwrite original amounts.
- Payments: PayPal first for international subscriptions; Curlec may be added later. Do not enable paid checkout until merchant onboarding, currency/plan configuration, webhooks, refunds/cancellation handling, and end-to-end sandbox/live tests are complete.
- Prices: proposed prices are not approved for publication. Keep paid pricing as “coming soon” until the owner completes price and plan review.
- Signup: password character count, confirm-password field, show/hide, mismatch validation, and allow user-controlled copy/paste. Never display or retain plaintext passwords after submission.
- Money: edit transactions, accounts, bills and categories; explicit income/expense/transfer labels and calm distinct colours plus symbols.
- Landing page: clear “Create your home” and “Have an account? Log in now” paths; international positioning and truthful early-access/payment status.

## Launch-critical implementation work
1. Build notification centre with read/unread state, unread count, event filtering, and real-time updates scoped to the active household. Add browser push only after service worker, push subscription storage, secure server sender, permission UX, and device testing are in place.
2. Reorder homepage by priority; remove Life Journey counters/milestones from the homepage; create a dedicated Journey destination. Show love notes on the recipient's homepage with unread state.
3. Add entitlement-aware Extras on the homepage. Locked cards must explain the upgrade; server-side/RLS entitlement checks must prevent direct writes to unavailable features.
4. Add password confirmation and character count to signup.
5. Audit and complete editing flows for transactions, accounts, bills and categories; add consistent category/type visual tokens.
6. Implement locale selection and translation dictionaries for English, Malay, Arabic and Chinese; test Arabic RTL. Implement locale-aware currency display and transaction currency storage without destructive conversion.
7. Replace Curlec-first billing with PayPal subscription integration. Keep all PayPal secrets server-side; verify webhook signatures and idempotency; map provider state to subscription entitlements. Do not simulate a paid state from a client redirect.
8. Complete privacy policy, terms, data deletion/export workflows, support/contact, time zones, accessibility, and full QA on iPhone Safari/PWA and desktop browsers.

## Release gates
- Do not announce global paid launch until PayPal merchant approval and sandbox plus live test transactions are verified.
- Do not represent browser notifications as device push. Device push requires granted permission and a tested push delivery service; in-app realtime only works while the app is connected.
- Do not show unapproved prices as available offers.
- Verify all subscription entitlements, private data boundaries, household isolation, account deletion, and backups before public promotion.
- Public early access can remain available without charging users while these gates are open.
