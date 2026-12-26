# Our Home — Auth email setup

## Current status
- Supabase's built-in email sender is still active.
- Its current project-wide limit is 2 emails per hour, and it is intended for testing rather than production.
- Password recovery redirects to the live GitHub Pages app, but the end-to-end email flow has not been re-tested because the built-in sender quota was reached.
- Brevo Free is the selected candidate for the first custom SMTP provider. No Brevo account, domain or SMTP credentials have been configured yet.
- Do not disable email confirmation to bypass the limit.

## What is needed first
1. Confirm the final Our Home brand name.
2. Register the final domain.
3. Choose an authentication sending subdomain, for example `auth.<your-domain>`.
4. Create a Brevo account and enable transactional email.
5. Verify the sending domain in Brevo. Copy the exact SPF and DKIM DNS records Brevo provides into the domain's DNS manager. Do not guess or reuse records from another domain.
6. Add a DMARC record after SPF/DKIM are in place. Start with a monitoring policy and tighten it after verifying alignment.

## Brevo SMTP details
Use the values shown in the Brevo account's SMTP page:
- SMTP host: `smtp-relay.brevo.com`
- Port: `587`
- Username: the SMTP login shown by Brevo (this may differ from the account email)
- Password: a Brevo SMTP key, not a Brevo API key
- Encryption: STARTTLS/TLS on port 587
- From address: a sender on the verified authentication subdomain, such as `no-reply@auth.<your-domain>`
- Sender name: the final approved app brand

Never paste SMTP credentials into this repository, browser code or ChatGPT chat. Enter them only in the Supabase Dashboard.

## Supabase configuration
In the Supabase Dashboard for project `nquvhvcxyymckwhjygvc`:
1. Open Authentication → Emails → SMTP Settings.
2. Enable custom SMTP.
3. Enter the Brevo host, port, SMTP login and SMTP key.
4. Set the From address and sender name to the verified sender.
5. Save and check the SMTP delivery logs in Brevo.

Then open Authentication → Rate Limits:
- Keep the per-user email cooldown at 60 seconds initially.
- Keep a conservative project-wide email limit at launch (start around 10 emails/hour; increase only after observing real demand and abuse patterns).
- Add CAPTCHA protection before opening public signup widely.
- Keep email confirmation enabled.

Supabase currently documents a 30-email/hour default after custom SMTP is enabled in the Dashboard. The built-in sender's 2-email/hour limit is not raised by upgrading the Supabase plan.

## Templates and redirects
- Keep password reset links routed to `https://theqassm.github.io/our-home/` until a custom app domain is configured.
- Check the Reset Password email template for any hard-coded localhost URL. Prefer Supabase's `{{ .ConfirmationURL }}` so the redirect supplied by the app is honoured.
- Keep confirmation, invitation and recovery links short-lived and test each flow after changing the sender.

## Required tests before public signup
- New signup confirmation email reaches an address outside the project team.
- Resend confirmation respects the per-user cooldown.
- Partner invitation email/link works.
- Password reset email opens the live app, not localhost.
- The recovery page accepts a new password and the new password works at login.
- Delivery is visible in Brevo logs and messages pass SPF/DKIM checks.

## Safety
Do not turn off email confirmation to remove the rate limit. Do not increase limits without CAPTCHA and monitoring. Keep authentication email separate from marketing mail and use a dedicated sender subdomain.
