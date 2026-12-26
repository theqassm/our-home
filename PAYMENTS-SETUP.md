# Our Home — Payment setup (PayPal first)

PayPal is the selected first payment provider. Checkout is intentionally disabled in the app until the PayPal integration, merchant account and test flows are complete.

## What exists today
- Subscription and trial records in Supabase.
- Server-side feature entitlement checks.
- A private owner billing dashboard.
- Curlec subscription Edge Functions from an earlier prototype. They remain deployed but are not used by the customer-facing subscription page.
- PayPal integration, merchant credentials and webhooks are not yet configured.

## PayPal setup — when the brand, prices and plan inclusions are approved

1. Create and verify a PayPal Business account that can receive recurring subscription payments in the intended markets.
2. Create a PayPal Developer app in Sandbox and obtain the REST Client ID and Secret.
3. Configure the product and billing plans using the final approved plan names, currencies, amounts and billing intervals.
4. Create a PayPal webhook for subscription lifecycle and payment events; copy its webhook ID.
5. Add credentials only in the Supabase Dashboard under Edge Functions → Secrets. The planned secret names are:
   - `PAYPAL_CLIENT_ID`
   - `PAYPAL_CLIENT_SECRET`
   - `PAYPAL_WEBHOOK_ID`
   - `PAYPAL_ENVIRONMENT` (sandbox until tests pass)
6. Implement and test subscription creation, approval return handling, cancellation, webhook signature verification, idempotency and subscription entitlement updates.
7. Test trial start, first charge, renewal, payment failure, recovery, cancellation, refund and duplicate webhook delivery in Sandbox.
8. Only after all tests pass and the user approves launch prices should Live credentials be added.

Never put credentials in GitHub, browser code, screenshots or chat messages.

## Currency and pricing
The app is intended for a global audience. Final plan prices and supported currencies have not been approved. The subscription page therefore shows plan names as coming soon and does not display or collect a payment. The final customer price must be shown in the selected currency before checkout.

## Curlec later (optional)
Curlec may be added later as a Malaysia-specific option. The deployed prototype uses the Curlec/Razorpay Subscriptions API and Checkout.js, but its merchant credentials are not configured and it must not be presented as a live payment method.

## Trial behaviour
New workspaces currently receive a 14-day trial record. The final PayPal integration must be tested to ensure a customer is not charged before the disclosed trial end date and can cancel before recurring billing starts.
