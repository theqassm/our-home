# Supabase Auth password security

## Current status
- The Our Home Supabase organisation is currently on the Free plan.
- Supabase's current Password Security documentation states that leaked-password protection (HaveIBeenPwned password checks) is available on Pro and above.
- The security advisor therefore reports **Leaked Password Protection Disabled**. This cannot be resolved on the current Free plan.
- Do not upgrade the project or organisation without the user's explicit approval of the recurring cost.

## After the owner approves a Pro upgrade
1. Upgrade the existing Supabase organisation/project to Pro through the Supabase Dashboard. Do not create a second project.
2. Open Authentication → Settings / Password Security in the project dashboard.
3. Enable leaked-password protection.
4. Set a server-side minimum password length of at least 10 characters.
5. Consider requiring digits, lowercase and uppercase letters, and symbols, balancing security with usability.
6. Keep email confirmation enabled.
7. Keep CAPTCHA enabled before public signup is opened widely.
8. Re-run the Supabase security advisor and confirm the leaked-password warning is gone.

## Current compensating controls
- The app's signup and password-change forms enforce a 10-character minimum in the client UI.
- The client-side rule is not a substitute for server-side Auth password settings or breached-password checking.
- Do not disable confirmation emails or relax rate limits to work around email delivery limits.

## Official reference
Supabase Password Security: https://supabase.com/docs/guides/auth/password-security

Supabase documents the HaveIBeenPwned Pwned Passwords API integration as the mechanism used to reject known leaked passwords, and notes that leaked-password protection is available on the Pro plan and above.
