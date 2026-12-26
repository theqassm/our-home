# Curlec billing setup for Our Home

Billing code is deployed, but live checkout is deliberately inactive until the merchant account and secrets are configured.

## Create a Curlec merchant account

1. Register at https://curlec.com/ and complete merchant onboarding.
2. Start in **Test mode** and generate a test Key ID and Key Secret.
3. Confirm that Subscriptions and MYR settlement are enabled for your merchant account. Curlec's Malaysia documentation lists recurring credit/debit cards, Touch 'n Go eWallet and Direct Debit; FPX is for one-time payments, not recurring billing.

## Add Edge Function secrets in Supabase

In the Supabase Dashboard for project `nquvhvcxyymckwhjygvc`, open **Edge Functions → Secrets** and add:

- `CURLEC_KEY_ID` — Curlec test or live Key ID.
- `CURLEC_KEY_SECRET` — matching Key Secret.
- `CURLEC_WEBHOOK_SECRET` — the signing secret you create when configuring the webhook.

Never put these values in GitHub, the browser, or a chat message. Use test keys first. Replace them with live keys only after a complete test purchase and cancellation have succeeded.

## Configure the Curlec webhook

Webhook URL:

`https://nquvhvcxyymckwhjygvc.supabase.co/functions/v1/curlec-webhook`

Subscribe to these events:

- `subscription.authenticated`
- `subscription.activated`
- `subscription.charged`
- `subscription.pending`
- `subscription.halted`
- `subscription.cancelled`
- `subscription.paused`
- `subscription.resumed`
- `subscription.completed`\n- `payment.failed`

Copy the webhook signing secret into the Supabase secret named `CURLEC_WEBHOOK_SECRET`.

## Published fee information to consider\n\nCurlec's Basic plan currently lists RM0 setup and no monthly or annual platform fee. Published Malaysia rates include 2.40% for domestic credit/debit cards and 1.50% for eWallets; recurring subscriptions use the standard transaction rate per collection, with Direct Debit pricing available by quote. Taxes may apply and your approved merchant agreement takes precedence. Verify current rates with Curlec before launch.\n\nOur current integration uses the Curlec/Razorpay Subscriptions API and Checkout.js. It supports weekly, monthly and yearly recurring plans. Lifetime access is not a recurring subscription and is not enabled.\n\n## Trial behaviour

The app starts a 14-day trial when a new workspace is created. If a customer authorises a subscription during the trial, Curlec is asked to start recurring billing at the trial end. Curlec may make a small card authorisation transaction, which its documentation says is refunded for a future-start subscription. The exact amount and supported payment methods depend on Curlec's merchant configuration.

## Current limitation

This integration is not ready to collect live money yet. The merchant account, test keys, webhook, customer cancellation flow, plan prices and tax/invoice obligations must be tested and approved before public paid subscriptions are enabled.
