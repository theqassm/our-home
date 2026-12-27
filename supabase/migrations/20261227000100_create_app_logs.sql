-- Our Home application error monitoring.
-- The service_role key is intentionally not exposed to browser clients.
create table if not exists public.app_logs (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  user_id uuid references auth.users(id) on delete set null,
  household_id uuid references public.households(id) on delete set null,
  action text,
  error_message text,
  metadata jsonb not null default '{}'::jsonb,
  severity text not null default 'error'
    check (severity in ('debug', 'info', 'warning', 'error', 'critical'))
);

create index if not exists app_logs_created_at_idx
  on public.app_logs (created_at desc);
create index if not exists app_logs_household_id_idx
  on public.app_logs (household_id);

alter table public.app_logs enable row level security;

-- Authenticated users may submit logs only for themselves and only for a
-- household they belong to. There is intentionally no client SELECT policy.
drop policy if exists app_logs_insert_own on public.app_logs;
create policy app_logs_insert_own
  on public.app_logs
  for insert
  to authenticated
  with check (
    user_id = (select auth.uid())
    and (
      household_id is null
      or private.is_member(household_id)
    )
  );

-- Supabase service_role bypasses RLS by design; no broad client-facing read
-- policy is created. Keep the service key in GitHub Actions secrets only.
comment on table public.app_logs is
  'Private application error logs. Client inserts are limited to the signed-in user; privileged monitoring reads use service_role.';
