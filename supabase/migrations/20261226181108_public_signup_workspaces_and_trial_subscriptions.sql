alter table public.households
  add column if not exists workspace_type text not null default 'couple',
  add column if not exists created_by uuid references public.profiles(id) on delete set null;

alter table public.households
  drop constraint if exists households_workspace_type_check;
alter table public.households
  add constraint households_workspace_type_check
  check (workspace_type in ('solo','couple','family'));

create table if not exists public.subscriptions (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null unique references public.households(id) on delete cascade,
  plan text not null default 'free' check (plan in ('free','premium','couple','family','founder_lifetime')),
  status text not null default 'free' check (status in ('trialing','active','free','past_due','canceled','expired')),
  billing_interval text not null default 'none' check (billing_interval in ('none','weekly','monthly','yearly','lifetime')),
  trial_starts_at timestamptz,
  trial_ends_at timestamptz,
  current_period_start timestamptz,
  current_period_end timestamptz,
  provider text,
  provider_customer_id text,
  provider_subscription_id text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists subscriptions_status_trial_end_idx
  on public.subscriptions(status, trial_ends_at);
alter table public.subscriptions enable row level security;
drop policy if exists subscriptions_member_read on public.subscriptions;
create policy subscriptions_member_read on public.subscriptions
  for select to authenticated using (private.is_member(household_id));
grant select on public.subscriptions to authenticated;
revoke insert, update, delete on public.subscriptions from anon, authenticated;

create or replace function public.handle_new_user_workspace()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_display_name text;
  v_workspace_name text;
  v_workspace_type text;
  v_plan text;
  v_household_id uuid;
begin
  v_display_name := left(coalesce(nullif(trim(new.raw_user_meta_data->>'display_name'), ''), split_part(coalesce(new.email, 'Member'), '@', 1), 'Member'), 80);
  v_workspace_type := coalesce(new.raw_user_meta_data->>'workspace_type', 'solo');
  if v_workspace_type not in ('solo','couple','family') then
    v_workspace_type := 'solo';
  end if;
  v_workspace_name := left(coalesce(nullif(trim(new.raw_user_meta_data->>'workspace_name'), ''),
    case v_workspace_type when 'couple' then 'Our Space' when 'family' then 'Our Family' else 'My Space' end), 80);
  v_plan := case v_workspace_type when 'couple' then 'couple' when 'family' then 'family' else 'premium' end;

  insert into public.profiles(id, person, display_name, currency, date_format, home_layout, preferences)
  values (new.id, v_display_name, v_display_name, 'MYR', 'en-GB', 'Cards', '{}'::jsonb)
  on conflict (id) do nothing;

  insert into public.households(name, workspace_type, created_by)
  values (v_workspace_name, v_workspace_type, new.id)
  returning id into v_household_id;

  insert into public.household_members(household_id, user_id)
  values (v_household_id, new.id)
  on conflict do nothing;

  insert into public.subscriptions(household_id, plan, status, billing_interval, trial_starts_at, trial_ends_at)
  values (v_household_id, v_plan, 'trialing', 'none', now(), now() + interval '14 days');

  return new;
end;
$$;

revoke all on function public.handle_new_user_workspace() from public, anon, authenticated;
drop trigger if exists on_auth_user_created_workspace on auth.users;
create trigger on_auth_user_created_workspace
  after insert on auth.users
  for each row execute function public.handle_new_user_workspace();
