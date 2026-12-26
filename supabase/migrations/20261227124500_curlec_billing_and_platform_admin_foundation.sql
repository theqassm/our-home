alter table public.subscriptions
 add column if not exists provider_plan_id text,
 add column if not exists provider_payment_id text,
 add column if not exists provider_status text,
 add column if not exists last_payment_at timestamptz,
 add column if not exists cancel_at_period_end boolean not null default false;
alter table public.subscriptions drop constraint if exists subscriptions_status_check;
alter table public.subscriptions add constraint subscriptions_status_check check(status in ('trialing','pending','active','free','past_due','paused','canceled','expired'));
create table if not exists public.billing_plans (
 id uuid primary key default gen_random_uuid(),plan text not null check(plan in ('premium','couple','family')),
 billing_interval text not null check(billing_interval in ('weekly','monthly','yearly')),
 amount_sen integer not null check(amount_sen>0),currency text not null default 'MYR',provider text not null default 'curlec',
 provider_plan_id text not null unique,created_at timestamptz not null default now(),unique(plan,billing_interval)
);
alter table public.billing_plans enable row level security;
create policy billing_plans_block_direct_access on public.billing_plans for all to authenticated using(false) with check(false);
revoke all on public.billing_plans from anon,authenticated;
create table if not exists public.billing_webhook_events (
 id uuid primary key default gen_random_uuid(),provider text not null default 'curlec',
 provider_event_id text not null unique,event_type text not null,payload jsonb not null,
 received_at timestamptz not null default now(),processed_at timestamptz
);
alter table public.billing_webhook_events enable row level security;
create policy billing_webhook_events_block_direct_access on public.billing_webhook_events for all to authenticated using(false) with check(false);
revoke all on public.billing_webhook_events from anon,authenticated;
create table if not exists public.platform_admins (
 user_id uuid primary key references public.profiles(id) on delete cascade,created_at timestamptz not null default now()
);
alter table public.platform_admins enable row level security;
create policy platform_admins_read_own on public.platform_admins for select to authenticated using(user_id=(select auth.uid()));
grant select on public.platform_admins to authenticated;
revoke insert,update,delete on public.platform_admins from anon,authenticated;
insert into public.platform_admins(user_id) values('e13f344a-b64c-4710-81b1-e032563a8817') on conflict do nothing;
create index if not exists subscriptions_provider_subscription_idx on public.subscriptions(provider_subscription_id);
create index if not exists billing_webhook_events_received_idx on public.billing_webhook_events(received_at desc);
