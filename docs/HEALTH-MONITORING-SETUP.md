# Our Home health monitoring setup

This change adds private application error logging and a scheduled GitHub Actions check.

## What is included

- `supabase/migrations/20261227000100_create_app_logs.sql` creates the private `app_logs` table and indexes.
- The browser app calls `logError()` when an operation fails. It records a shortened error message and limited technical metadata; it does not record passwords, tokens, message bodies or stack traces.
- `.github/workflows/health-check.yml` runs every six hours and checks the previous six-hour window.
- If there are more than five error-level rows, the workflow opens a GitHub Issue. It avoids creating another issue while an earlier health alert remains open.

## Required one-time setup

1. Apply the database migration to the Our Home Supabase project.
2. In the GitHub repository, open **Settings → Secrets and variables → Actions → New repository secret**.
3. Add `SUPABASE_URL` with the project URL (the public project URL is not a password).
4. Add `SUPABASE_SERVICE_KEY` with the project's server-side service-role/secret key. Copy it directly from the Supabase dashboard into GitHub's secret field. Never put it in app code, a commit, an issue, or a chat.
5. Save the secret and run **Actions → Our Home health check → Run workflow** once to verify it.

The workflow uses GitHub's automatically provided token to create issues. No separate GitHub token secret is needed.

## Security notes

- The service key bypasses row-level security. It is used only by the scheduled workflow.
- Authenticated browser users have insert-only access to their own logs, with household membership validation. There is no browser SELECT policy for these logs.
- GitHub Issues contain only an aggregate count and workflow link, not raw log rows.
- The workflow is best-effort scheduled monitoring; GitHub may delay scheduled runs.
