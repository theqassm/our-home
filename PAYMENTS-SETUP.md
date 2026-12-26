# Curlec billing setup for Our Home

Billing code is deployed, but live checkout is deliberately inactive until the merchant account and secrets are configured.

## Create a Curlec merchant account

1. Register at https://curlec.com/ and complete merchant onboarding.
2. Start in **Test mode** and generate a test Key ID and Key Secret.
3. Confirm with Curlec that recurring card subscriptions and MYR settlement are enabled for your merchant account.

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
- `subscription.completed`

Copy the webhook signing secret into the Supabase secret named `CURLEC_WEBHOOK_SECRET`.

## Trial behaviour

The app starts a 14-day trial when a new workspace is created. If a customer authorises a subscription during the trial, Curlec is asked to start recurring billing at the trial end. Curlec may make a small card authorisation transaction, which its documentation says is refunded for a future-start subscription. The exact amount and supported payment methods depend on Curlec's merchant configuration.

## Current limitation

This integration is not ready to collect live money yet. The merchant account, test keys, webhook, customer cancellation flow, plan prices and tax/invoice obligations must be tested and approved before public paid subscriptions are enabled.
