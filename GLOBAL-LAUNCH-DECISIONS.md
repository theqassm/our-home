# Global launch decisions and implementation checklist

Approved product direction (2026-12-27)

## Confirmed decisions
- Notifications: all important household activity; live in-app updates, short-lived toast/pop-up, persistent unread count, notification history, and optional device push where supported and permission is granted.
- Homepage: priority order (urgent/overdue, today, money, partner/love notes, included extras). Life Journey and milestones belong on their own page, not the homepage.
- Extras: keep extras accessible from the homepage; included features are available, while unavailable features appear as locked upgrade cards. Enforce entitlements in the database/RLS and server functions, not only by hiding UI.
- Languages at initial localisation: English, Malay, Arabic, and Chinese. Add a language selector and use proper RTL layout for Arabic. Translation must cover app UI, landing page, validation, and notification text.
- Currency: suggest a default from the device time zone first, then browser locale region, allow manual selection, store original transaction currency and amount, and only convert summaries using a dated reference exchange rate. The Money page currently uses Frankfurter reference rates with a 12-hour local cache and shows the rate date; if rates are unavailable, it falls back to original-currency totals. Never overwrite original amounts.
- Payments: PayPal first for international subscriptions; Curlec may be added later. Do not enable paid checkout until merchant onboarding, currency/plan configuration, webhooks, refunds/cancellation handling, and end-to-end sandbox/live tests are complete.
- Prices: proposed Malaysian launch prices may be displayed only as clearly labelled, non-binding indicative prices while checkout remains disabled: Premium RM9.90/month or RM99/year (7-day early supporter RM74.90 for year one); Couple RM16.90/month or RM169/year (early supporter RM126.90 for year one); Family RM24.90/month or RM249/year (early supporter RM186.90 for year one). The owner must approve final inclusions, taxes, currencies and renewal terms before checkout opens.
- Signup: password character count, confirm-password field, show/hide, mismatch validation, and allow user-controlled copy/paste. Never display or retain plaintext passwords after submission.
- Money: edit transactions, accounts, bills and categories; explicit income/expense/transfer labels and calm distinct colours plus symbols.
- Landing page: clear “Create your home” and “Have an account? Log in now” paths; international positioning and truthful early-access/payment status.

## Launch-critical implementation work
1. Implemented: notification centre with read/unread state, unread count, notification history, event filtering and live in-app updates scoped to the active household. The service worker now supports static app-shell caching and offline navigation fallback. Remaining: optional browser/device push requires push subscription storage, a secure server sender, VAPID keys, permission UX and device testing. Do not represent in-app realtime as device push.
2. Implemented: homepage priority panel, separate Life Journey destination, and recipient homepage love notes with persistent unread/read state.
3. Implemented: entitlement-aware Home Extras on the homepage, locked cards identify the required plan, and server-side/RLS checks enforce Family and Cycle feature writes.
4. Implemented: signup confirmation, live character count, show/hide controls and mismatch validation. Password recovery has a dedicated live-app reset screen; end-to-end email verification remains blocked by the built-in SMTP limit until custom SMTP is configured.
5. Implemented: edit flows for transactions, accounts, bills and category names; money-in/out labels and distinct visual tokens are present. Full device/runtime QA remains.
5a. Implemented: calendar event, individual shift, saved shift template and recurring shift-rule edit/delete flows. Recurring-rule changes can optionally refresh future generated shifts; past shifts remain, and individual shift edits detach from their rule. Full runtime QA remains.
6. Implemented in the current build: English, Malay, Arabic and Chinese selection; RTL direction for Arabic; translated landing/auth screens, navigation, modal fields/placeholders, common buttons, notifications and key homepage/help copy. Remaining: full translation review, transactional email templates and device QA. Currency formatting and original-currency storage are active; dated monthly reference conversion is implemented.
7. Replace Curlec-first billing with PayPal subscription integration. Keep all PayPal secrets server-side; verify webhook signatures and idempotency; map provider state to subscription entitlements. Do not simulate a paid state from a client redirect.
8. Complete privacy policy, terms, data deletion/export workflows, support/contact, time zones, accessibility, and full QA on iPhone Safari/PWA and desktop browsers.

## Release gates
- Do not announce global paid launch until PayPal merchant approval and sandbox plus live test transactions are verified.
- Do not represent browser notifications as device push. Device push requires granted permission and a tested push delivery service; in-app realtime only works while the app is connected.
- Do not show unapproved prices as available offers.
- Verify all subscription entitlements, private data boundaries, household isolation, account deletion, and backups before public promotion.
- Public early access can remain available without charging users while these gates are open.
