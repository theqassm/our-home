# Our Home — Public Paid Launch Checklist

## Already built
- Public early-access landing page and signup.
- PWA install support from the landing page and app, service-worker caching for the static app shell, and a friendly offline navigation fallback. Household data sync still requires internet; offline writes and push notifications are not implemented.
- Calendar event create/edit/delete, individual work-shift create/edit/delete, saved custom shift template create/edit/delete, and recurring shift-rule create/edit/delete. Editing an individual generated shift detaches it from its recurring rule; rule edits can optionally refresh future generated shifts while preserving past shifts.
- Landing page displays proposed Malaysian MYR monthly/yearly plan prices in English, Malay, Arabic and Chinese. The 7-day early-supporter price is clearly limited to the first year; checkout remains disabled and no payment details are collected.
- Solo, Couple and Family workspaces.
- 14-day trial records.
- One-use partner invitation links and multiple workspace membership.
- Child profiles and child expenses.
- Private period and cycle tracking.
- Subscription records and server-side plan entitlements for Family and Premium/Couple/Family cycle access.
- Private owner billing dashboard.
- Data backup/export.
- Household currency preference, locale-based suggestion, original-currency transaction storage, and timestamped indicative monthly conversions. Original transaction amounts/currencies remain unchanged; if rates are unavailable, the app falls back to original-currency grouping.
- In-app household notifications, unread badge and short-lived toast alerts.
- Recipient-only Love Notes with per-user unread/read state on Home and Little Things.
- Plan-aware locked cards for Family and Cycle features on the homepage.

## Verified readiness checks (2026-12-27)
- Supabase project is active and healthy in Singapore.
- Row-level security is enabled on all 39 public tables; no public table was found without RLS.
- Supabase security advisor currently reports leaked-password protection disabled. Enabling it requires an approved Supabase Pro upgrade; do not bypass this by disabling email confirmation.
- Payment checkout remains disabled. Proposed prices on the landing page are informational only and not purchasable.

## Required before public paid launch

### Brand, email and account access
- [ ] Choose the final brand name and secure the domain.
- [ ] Verify a sending subdomain and configure custom SMTP (Brevo is the current free-tier candidate).
- [ ] Add SPF and DKIM records; publish DMARC after sender alignment is verified.
- [ ] Keep per-user cooldowns and conservative hourly limits; do not disable email confirmation or remove abuse protection.
- [ ] Re-test signup confirmation and password recovery using the verified sender.
- [ ] Configure and verify the Supabase Auth Site URL and redirect allowlist for the live app (`https://theqassm.github.io/our-home/`); test recovery links end to end.
- [ ] Configure CAPTCHA protection and confirm abuse limits before opening signup widely.
- [ ] Upgrade the Supabase project from Free to Pro (requires explicit billing approval) to enable leaked-password protection in Auth; then configure it and verify password strength settings.
- [ ] Complete self-service account deletion and the shared-workspace data handover process.

### Plans and payments
- [ ] Confirm final plan inclusions and weekly/monthly/yearly prices.
- [ ] Confirm supported currencies, local display rules, taxes and renewal terms.
- [ ] Decide whether a lifetime offer exists, its price, quantity cap and exact scope.
- [ ] Create and verify a PayPal Business account.
- [ ] Create PayPal Sandbox and Live REST apps; configure credentials only as Supabase Edge Function secrets.
- [ ] Implement PayPal subscription creation, approval return flow, cancellation and verified webhooks.
- [ ] Configure the PayPal webhook and store its webhook ID securely.
- [ ] Test trial authorisation, first charge, renewal, failed payment, retry, cancellation, refund and duplicate webhook handling.
- [ ] Verify every paid feature is enforced server-side and that expired users retain read/export access as intended.
- [ ] Curlec is optional for a later Malaysia-specific payment phase; it is not the first-launch payment dependency.

### Legal, support and quality
- [ ] Publish a reviewed privacy notice, terms of service and refund/cancellation policy.
- [ ] Complete Malaysian PDPA and applicable international privacy review.
- [ ] Add a real support email and legal business identity.
- [ ] Confirm merchant tax/invoice obligations and settlement account.
- [ ] Test on iPhone Safari, Android Chrome and desktop browsers.
- [ ] Test realtime notifications, offline/reconnect behaviour, backups and account recovery.
- [ ] Add the required `SUPABASE_URL` and `SUPABASE_SERVICE_KEY` GitHub Actions secrets and confirm the private error-monitoring workflow runs successfully.
- [ ] Complete interface localisation for English, Malay, Arabic and Chinese, including Arabic right-to-left layout and translated transactional emails.
- [ ] Decide and implement device/browser push notifications if alerts must arrive while the app is closed; current live notifications are in-app while the app is open.
- [ ] Complete end-to-end runtime QA of currency selection, mixed-currency records, timestamped FX conversions and cache/fallback behaviour, workspace switching, partner invitations and every create/edit/delete flow.
- [ ] Only then enable live checkout and announce paid subscriptions.

## Current payment status
- PayPal is the selected first payment provider but is not integrated yet.
- Existing Curlec Edge Functions are a dormant prototype and are not called by the customer-facing subscription page.
- The customer-facing app keeps checkout disabled and displays early-access status until PayPal setup and tests are complete.
- No payment credentials should ever be committed to GitHub or shared in chat.

## Important
Never commit payment secrets or Supabase secret keys to GitHub or put them in browser code. Add them only as Supabase Edge Function secrets.
