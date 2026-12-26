# Our Home — Public Paid Launch Checklist

## Already built
- Public early-access landing page and signup.
- Solo, Couple and Family workspaces.
- 14-day trial records.
- One-use partner invitation links and multiple workspace membership.
- Child profiles and child expenses.
- Private period and cycle tracking.
- Subscription records and plan entitlements for Family and Premium write access.
- Curlec subscription Edge Functions and webhook endpoint deployed in Supabase.
- Private owner billing dashboard.
- Data backup/export.

## Required before paid launch
- [ ] Choose the final brand name and secure the domain.
- [ ] Confirm final plan inclusions and weekly/monthly/yearly prices.
- [ ] Decide whether the lifetime offer exists, its price, quantity cap and exact scope.
- [ ] Create and verify a Curlec merchant account.
- [ ] Add Curlec test credentials as Supabase Edge Function secrets: CURLEC_KEY_ID and CURLEC_KEY_SECRET.
- [ ] Configure a Curlec test webhook and add CURLEC_WEBHOOK_SECRET in Supabase.
- [ ] Test trial authorisation, first charge, renewal, failed payment, retry, cancellation and refund handling.
- [ ] Complete feature gating for every paid feature and confirm read-only access/export after expiry.
- [ ] Add self-service account deletion and a documented shared-data handover process.
- [ ] Complete privacy notice, terms, refund policy and PDPA review.
- [ ] Add a real support email and legal business identity.
- [ ] Confirm merchant tax/invoice obligations and settlement account.
- [ ] Test on iPhone Safari, Android Chrome and desktop browsers.
- [ ] Only then replace test credentials with live credentials and announce paid subscriptions.

## Curlec webhook
Endpoint: https://nquvhvcxyymckwhjygvc.supabase.co/functions/v1/curlec-webhook

Events:
- subscription.authenticated
- subscription.activated
- subscription.charged
- subscription.pending
- subscription.halted
- subscription.cancelled
- subscription.paused
- subscription.resumed
- subscription.completed
- payment.failed

## Important
Never commit payment secrets or Supabase secret keys to GitHub or put them in browser code. Add them only as Supabase Edge Function secrets.
