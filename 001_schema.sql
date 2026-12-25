-- Our Home: tables. Run once, before 002_security.sql.
create extension if not exists pgcrypto;

create table public.households(id uuid primary key default gen_random_uuid(), name text not null, created_at timestamptz not null default now());
create table public.profiles(
  id uuid primary key references auth.users(id) on delete cascade,
  person text not null check (person in ('Iman','Haiydar')),
  display_name text not null check (length(display_name) between 1 and 40),
  currency text not null default 'MYR', date_format text not null default 'en-GB',
  home_layout text not null default 'Cards' check (home_layout in ('Cards','Dashboard','My day')),
  preferences jsonb not null default '{}', updated_at timestamptz not null default now());
create table public.household_members(
  household_id uuid not null references public.households on delete cascade,
  user_id uuid not null unique references public.profiles on delete cascade,
  primary key (household_id,user_id));

-- Every record: owner_id NULL = shared (both edit). owner_id set = personal (owner edits, partner reads).
do $$
declare t record;
begin
 for t in select * from (values
  ('categories', $c$name text not null, kind text not null check (kind in ('income','expense'))$c$),
  ('financial_accounts', $c$name text not null, kind text not null check (kind in ('bank','ewallet','cash')), currency text not null default 'MYR', opening_balance numeric(14,2) not null default 0, archived boolean not null default false$c$),
  ('bills', $c$name text not null, amount numeric(14,2) not null check (amount>=0), due_date date not null, repeat_day int check (repeat_day between 1 and 31), responsible uuid references public.profiles, active boolean not null default true$c$),
  ('debts', $c$creditor text not null, original_amount numeric(14,2) not null check (original_amount>=0), monthly_repayment numeric(14,2) not null default 0 check (monthly_repayment>=0), due_day int check (due_day between 1 and 31)$c$),
  ('savings_goals', $c$name text not null, target numeric(14,2) not null check (target>0)$c$),
  ('chores', $c$title text not null, frequency text not null check (frequency in ('once','daily','weekly','fortnightly','monthly','yearly','custom')), interval_days int check (interval_days>0), assignee uuid references public.profiles, takes_turns boolean not null default false, next_due date not null$c$),
  ('recurring_shift_rules', $c$person_id uuid not null references public.profiles, pattern jsonb not null, start_date date not null, end_date date$c$),
  ('calendar_events', $c$title text not null check (length(title) between 1 and 120), kind text not null default 'appointment' check (kind in ('appointment','family_date','reminder')), event_date date not null, start_time time, end_time time, notes text$c$)
 ) v(name,cols)
 loop
  execute format('create table public.%I(
    id uuid primary key default gen_random_uuid(),
    household_id uuid not null references public.households on delete cascade,
    owner_id uuid references public.profiles,
    %s,
    created_by uuid references public.profiles,
    created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
    unique (household_id,id))', t.name, t.cols);
  execute format('create index on public.%I(household_id,owner_id)', t.name);
 end loop;
end $$;

create table public.schedules(
  id uuid primary key default gen_random_uuid(), household_id uuid not null references public.households on delete cascade,
  owner_id uuid not null references public.profiles,
  work_date date not null,
  status text not null check (status in ('morning','evening','full','custom','off','annual','mc','unpaid')),
  start_time time, end_time time, break_minutes int not null default 0 check (break_minutes between 0 and 720),
  rule_id uuid, cancelled boolean not null default false, notes text,
  created_by uuid references public.profiles, created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  unique (household_id,id), foreign key (household_id,rule_id) references public.recurring_shift_rules(household_id,id),
  check (status not in ('morning','evening','full','custom') or (start_time is not null and end_time is not null)));
create index on public.schedules(household_id,work_date);

create table public.budgets(
  id uuid primary key default gen_random_uuid(), household_id uuid not null references public.households on delete cascade,
  owner_id uuid references public.profiles, category_id uuid not null, month date not null, amount numeric(14,2) not null check (amount>=0),
  created_by uuid references public.profiles, created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  foreign key (household_id,category_id) references public.categories(household_id,id));

-- Balances are calculated from transactions, never stored. A transfer is neither income nor expense.
create table public.transactions(
  id uuid primary key default gen_random_uuid(), household_id uuid not null references public.households on delete cascade,
  owner_id uuid references public.profiles,
  type text not null check (type in ('income','expense','transfer')),
  scope text not null default 'personal' check (scope in ('personal','shared')),
  amount numeric(14,2) not null check (amount>0), currency text not null default 'MYR',
  category_id uuid, account_id uuid, to_account_id uuid, bill_id uuid, debt_id uuid,
  txn_date date not null default current_date, description text not null default '', notes text,
  created_by uuid references public.profiles, created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  foreign key (household_id,category_id) references public.categories(household_id,id),
  foreign key (household_id,account_id) references public.financial_accounts(household_id,id),
  foreign key (household_id,to_account_id) references public.financial_accounts(household_id,id),
  foreign key (household_id,bill_id) references public.bills(household_id,id),
  foreign key (household_id,debt_id) references public.debts(household_id,id),
  check (type<>'transfer' or (account_id is not null and to_account_id is not null and account_id<>to_account_id)),
  check (type='transfer' or to_account_id is null));
create index on public.transactions(household_id,txn_date);

-- Entries in a goal or chore history take their ownership from the parent record.
create table public.savings_transactions(
  id uuid primary key default gen_random_uuid(), household_id uuid not null references public.households on delete cascade,
  owner_id uuid references public.profiles, goal_id uuid not null, contributor uuid not null references public.profiles,
  amount numeric(14,2) not null check (amount<>0), txn_date date not null default current_date, note text,
  created_by uuid references public.profiles, created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  foreign key (household_id,goal_id) references public.savings_goals(household_id,id) on delete cascade);
create table public.chore_completions(
  id uuid primary key default gen_random_uuid(), household_id uuid not null references public.households on delete cascade,
  owner_id uuid references public.profiles, chore_id uuid not null, done_by uuid not null references public.profiles,
  done_at timestamptz not null default now(),
  created_by uuid references public.profiles, created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  foreign key (household_id,chore_id) references public.chores(household_id,id) on delete cascade);

-- Only you can see your reminders and notifications.
create table public.reminders(
  id uuid primary key default gen_random_uuid(), household_id uuid not null references public.households on delete cascade,
  user_id uuid not null references public.profiles, title text not null, remind_at timestamptz not null, done boolean not null default false,
  created_at timestamptz not null default now());
create table public.notifications(
  id uuid primary key default gen_random_uuid(), household_id uuid not null references public.households on delete cascade,
  user_id uuid not null references public.profiles, message text not null, read boolean not null default false,
  created_at timestamptz not null default now());

-- Period / symptom entries: private unless the owner switches sharing on (partner can then read only).
create table public.health_entries(
  id uuid primary key default gen_random_uuid(), household_id uuid not null references public.households on delete cascade,
  owner_id uuid not null references public.profiles, entry_date date not null,
  kind text not null check (kind in ('period_start','symptom')), note text, shared boolean not null default false,
  created_at timestamptz not null default now());

create table public.activity_logs(
  id bigint generated always as identity primary key, household_id uuid not null references public.households on delete cascade,
  actor_id uuid, action text not null, table_name text not null, record_id uuid not null,
  old_value jsonb, new_value jsonb, created_at timestamptz not null default now());
create index on public.activity_logs(household_id,created_at desc);
