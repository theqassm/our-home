-- Our Home: shared household work and family-life features.
create table if not exists public.work_bookings (
 id uuid primary key default gen_random_uuid(), household_id uuid not null references public.households(id) on delete cascade,
 owner_id uuid not null references public.profiles(id), title text not null, client_name text, location text,
 work_date date not null, start_time time, end_time time, status text not null default 'confirmed',
 expected_amount numeric(12,2) not null default 0 check (expected_amount>=0),
 actual_amount numeric(12,2), payment_status text not null default 'pending' check (payment_status in ('pending','received','partial','not_applicable')),
 notes text, created_by uuid references public.profiles(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.couple_time (
 id uuid primary key default gen_random_uuid(), household_id uuid not null references public.households(id) on delete cascade,
 created_by uuid not null references public.profiles(id), event_date date not null, time_window text,
 activity text not null default 'Quality time', note text, status text not null default 'planned' check(status in ('planned','completed','rescheduled','skipped')),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.shopping_items (
 id uuid primary key default gen_random_uuid(), household_id uuid not null references public.households(id) on delete cascade,
 item text not null, quantity text, category text, notes text, assigned_to uuid references public.profiles(id),
 purchased boolean not null default false, added_by uuid not null references public.profiles(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.appreciation_notes (
 id uuid primary key default gen_random_uuid(), household_id uuid not null references public.households(id) on delete cascade,
 author_id uuid not null references public.profiles(id), recipient_id uuid references public.profiles(id),
 note text not null, created_at timestamptz not null default now()
);
create table if not exists public.date_plans (
 id uuid primary key default gen_random_uuid(), household_id uuid not null references public.households(id) on delete cascade,
 title text not null, plan_date date, location text, notes text, budget numeric(12,2), status text not null default 'idea',
 created_by uuid not null references public.profiles(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.household_documents (
 id uuid primary key default gen_random_uuid(), household_id uuid not null references public.households(id) on delete cascade,
 title text not null, category text, reference_note text, expiry_date date, reminder_date date, notes text,
 created_by uuid not null references public.profiles(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.weekly_plans (
 id uuid primary key default gen_random_uuid(), household_id uuid not null references public.households(id) on delete cascade,
 week_start date not null, title text not null, details text, assigned_to uuid references public.profiles(id),
 completed boolean not null default false, created_by uuid not null references public.profiles(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index if not exists work_bookings_household_date_idx on public.work_bookings(household_id,work_date);
create index if not exists couple_time_household_date_idx on public.couple_time(household_id,event_date);
create index if not exists shopping_items_household_purchased_idx on public.shopping_items(household_id,purchased);
create index if not exists date_plans_household_date_idx on public.date_plans(household_id,plan_date);
create index if not exists household_documents_household_expiry_idx on public.household_documents(household_id,expiry_date);
create index if not exists weekly_plans_household_week_idx on public.weekly_plans(household_id,week_start);
do $$
declare t text;
begin
 foreach t in array array['work_bookings','couple_time','shopping_items','appreciation_notes','date_plans','household_documents','weekly_plans'] loop
  execute format('alter table public.%I enable row level security',t);
  execute format('drop policy if exists household_members_all on public.%I',t);
  execute format('create policy household_members_all on public.%I for all to authenticated using (private.is_member(household_id)) with check (private.is_member(household_id))',t);
  execute format('grant select,insert,update,delete on public.%I to authenticated',t);
 end loop;
end $$;
create or replace function private.notify_household_change()
returns trigger language plpgsql security definer
set search_path = pg_catalog, public, private
as $$
declare h uuid; actor uuid; verb text; msg text;
begin
 if TG_OP='DELETE' then h:=OLD.household_id; else h:=NEW.household_id; end if;
 actor:=auth.uid();
 if h is null or actor is null or not private.is_member(h) then
  if TG_OP='DELETE' then return OLD; else return NEW; end if;
 end if;
 verb:=case TG_OP when 'INSERT' then 'added' when 'UPDATE' then 'updated' else 'removed' end;
 msg:=case TG_TABLE_NAME
  when 'work_bookings' then 'A work or babysitting booking was '
  when 'transactions' then 'A money transaction was '
  when 'schedules' then 'A work shift was '
  when 'calendar_events' then 'A calendar event was '
  when 'chores' then 'A household task was '
  when 'chore_completions' then 'A task completion was '
  when 'reminders' then 'A reminder was '
  when 'savings_transactions' then 'A savings entry was '
  when 'shopping_items' then 'A shopping item was '
  when 'date_plans' then 'A date plan was '
  when 'weekly_plans' then 'A weekly plan was '
  when 'household_documents' then 'A household document reminder was '
  when 'appreciation_notes' then 'A Little Things note was '
  when 'bills' then 'A bill was '
  when 'financial_accounts' then 'A money account was '
  when 'savings_goals' then 'A savings goal was '
  else 'A household item was ' end || verb || '.';
 insert into public.notifications(household_id,user_id,message,read,created_at)
 select h, hm.user_id, msg, false, now() from public.household_members hm where hm.household_id=h;
 if TG_OP='DELETE' then return OLD; else return NEW; end if;
end $$;
revoke all on function private.notify_household_change() from public, anon, authenticated;
do $$
declare t text;
begin
 foreach t in array array['work_bookings','transactions','schedules','calendar_events','chores','chore_completions','reminders','savings_transactions','shopping_items','date_plans','weekly_plans','household_documents','appreciation_notes','bills','financial_accounts','savings_goals'] loop
  execute format('drop trigger if exists notify_household_change on public.%I',t);
  execute format('create trigger notify_household_change after insert or update or delete on public.%I for each row execute function private.notify_household_change()',t);
 end loop;
end $$;
alter publication supabase_realtime add table public.work_bookings, public.couple_time, public.shopping_items, public.appreciation_notes, public.date_plans, public.household_documents, public.weekly_plans;
