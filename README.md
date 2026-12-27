# Our Home

A shared personal, couple and family life-management app for everyday plans, tasks, money, schedules and household routines.

**Public early-access site:** https://theqassm.github.io/our-home/welcome.html  
**App:** https://theqassm.github.io/our-home/

The product is in early access. Proposed Malaysian plan prices are informational only; paid checkout is disabled and no payment details are collected.

## Product experience

- Personal, couple and family workspaces, with invitation links and workspace switching.
- Home dashboard with priority overview, love notes and plan-aware Home Extras.
- Money tracking with original transaction currencies preserved and an indicative monthly household-currency summary using timestamped reference rates.
- Calendar, work schedules, recurring shifts, chores, reminders and weekly planning.
- Shopping, couple time, date plans, documents and Life Journey.
- Private cycle tracker and family/child profiles with plan entitlements.
- In-app notifications with live updates scoped to the active workspace.
- English, Malay, Arabic and Chinese localisation is being completed. Arabic uses right-to-left layout.
- Backup/export for workspace and personal records.

## Architecture

- Static frontend: GitHub Pages.
- Authentication, database, row-level security and realtime: Supabase.
- Current Supabase project region: Singapore.
- The frontend uses only the Supabase publishable key. Never place service-role keys, secret keys, payment credentials or webhook secrets in browser code or GitHub.
- Exchange-rate summaries use Frankfurter reference rates; the app preserves original transaction amounts/currencies and shows the observation date.

## Main files

| File | Purpose |
|---|---|
| `index.html` | Main app, authentication and client-side screens |
| `welcome.html` | Public multilingual landing page |
| `manifest.webmanifest` | Web app manifest |
| `icon.png` | App icon |
| `service-worker.js` | Offline app-shell caching and navigation fallback |
| `offline.html` | Offline fallback page |
| `001_schema.sql` | Initial database schema reference |
| `002_security.sql` | Initial security/RLS reference |
| `PUBLIC-LAUNCH-CHECKLIST.md` | Release blockers and QA gates |
| `GLOBAL-LAUNCH-DECISIONS.md` | Approved product direction |
| `EMAIL-SETUP.md` | Custom SMTP setup runbook |
| `PAYMENTS-SETUP.md` | Current PayPal-first payment setup |
| `PRIVACY-POLICY-DRAFT.md` | Privacy notice draft for legal review |
| `TERMS-OF-SERVICE-DRAFT.md` | Terms draft for legal review |

## Development notes

1. Work in a feature branch.
2. Make a focused change and validate the inline JavaScript syntax in `index.html` or `welcome.html`.
3. Open a pull request into `main`.
4. Merge only after reviewing the diff and confirming the change does not expose secrets or weaken RLS.
5. Wait for the GitHub Pages workflow to complete before treating the change as deployed.
6. Test the live flow on iPhone Safari; syntax checks alone are not runtime QA.

Do not reset the Supabase project or rerun the initial schema files against the existing production database. Use reviewed, additive migrations for future schema changes.

## Release status

A public early-access experience can remain available without collecting payment. Do not announce a global paid launch until the remaining items in `PUBLIC-LAUNCH-CHECKLIST.md` are complete, including custom SMTP, leaked-password protection, account deletion and workspace handover, reviewed legal documents, support/business details, PayPal merchant setup, payment tests, accessibility and device QA.
