# Our Home payment setup (Curlec)

The app is prepared for recurring subscriptions through Razorpay Curlec. **Do not accept real payments until test mode has passed end-to-end and the merchant account is approved for live recurring payments.**

## Plans currently configured in the checkout function

Prices are per workspace, not per adult:

| Plan | Weekly | Monthly | Yearly |
|---|---:|---:|---:|
| Premium / Solo | RM4.90 | RM9.90 | RM99 |
| Couple | RM6.90 | RM16.90 | RM169 |
| Family | RM8.90 | RM22.90 | RM229 |

The 14-day trial is created at signup. If a member authorises a subscription before the trial ends, the subscription's first billing date is scheduled after the trial. Curlec may collect a small RM5 authorisation transaction for a future-start subscription and automatically refund it; the normal recurring plan charge begins at the scheduled start date.

The founder workspace is complimentary and cannot be charged.

## Configure Curlec credentials

1. Open the Razorpay Curlec dashboard and switch to **Test mode**.
2. Generate the test API Key ID and Key Secret.
3. In the Supabase dashboard for project `nquvhvcxyymckwhjygvc`, open **Edge Functions → Secrets**.
4. Add these secrets (never put their values in GitHub or the app):
   - `CURLEC_KEY_ID`
   - `CURLEC_KEY_SECRET`
   - `CURLEC_WEBHOOK_SECRET`
5. The Supabase project URL and server-side Supabase key are supplied by the Edge Function environment. The functions support the current secret-key environment and the legacy server key fallback.

## Configure the Curlec webhook

Set the webhook URL to:

`https://nquvhvcxyymckwhjygvc.supabase.co/functions/v1/curlec-webhook`

Use the same webhook secret value as `CURLEC_WEBHOOK_SECRET`. Enable these subscription events:

- `subscription.authenticated`
- `subscription.activated`
- `subscription.charged`
- `subscription.pending`
- `subscription.halted`
- `subscription.paused`
- `subscription.resumed`
- `subscription.cancelled`
- `subscription.completed`
- `subscription.expired`

## Test before going live

1. Create a new test account (do not use the founder account).
2. Confirm a 14-day trial is visible under **More → Membership & billing**.
3. Choose a plan and complete the test authorisation in Curlec Checkout.
4. Confirm the subscription is recorded in Supabase and the webhook events are received.
5. Test cancellation at period end and a failed payment in Curlec test mode.
6. Check **More → Owner tools → Open billing dashboard**. Confirm trial counts, paid counts, past-due count and estimated MRR.
7. Only after all tests pass, replace the test credentials and webhook secret with the live credentials from an approved Curlec account and repeat a small live verification.

## Important launch notes

- Signup and the 14-day trial do not collect payment details.
- The payment UI is connected to the Edge Functions, but checkout will return a setup message until the Curlec secrets above are configured.
- Prices are the current proposed launch prices. Review them before public paid launch.
- Lifetime access is not included as a normal plan. If offered later, keep it as a limited founder promotion rather than an unlimited public entitlement.
- Do not share API keys, webhook secrets, Supabase secret keys or service-role keys in chat, screenshots, or source control.
