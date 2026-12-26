create table if not exists public.child_profiles (
 id uuid primary key default gen_random_uuid(),household_id uuid not null references public.households(id) on delete cascade,
 name text not null check(length(trim(name)) between 1 and 40),date_of_birth date,notes text,
 created_by uuid not null references public.profiles(id) on delete restrict,created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),constraint child_profiles_id_household_unique unique(id,household_id)
);
create index if not exists child_profiles_household_created_idx on public.child_profiles(household_id,created_at);
create table if not exists public.child_expenses (
 id uuid primary key default gen_random_uuid(),household_id uuid not null references public.households(id) on delete cascade,
 child_id uuid not null,paid_by uuid not null references public.profiles(id) on delete restrict,
 category text not null default 'Other',description text not null check(length(trim(description)) between 1 and 120),
 amount numeric(12,2) not null check(amount>0),currency text not null default 'MYR',expense_date date not null default current_date,
 notes text,created_by uuid not null references public.profiles(id) on delete restrict,created_at timestamptz not null default now(),
 constraint child_expenses_child_household_fk foreign key(child_id,household_id) references public.child_profiles(id,household_id) on delete cascade
);
create index if not exists child_expenses_household_date_idx on public.child_expenses(household_id,expense_date desc);
create index if not exists child_expenses_child_date_idx on public.child_expenses(child_id,expense_date desc);
alter table public.child_profiles enable row level security;
create policy child_profiles_read on public.child_profiles for select to authenticated using(private.is_member(household_id));
create policy child_profiles_insert on public.child_profiles for insert to authenticated with check(private.is_member(household_id) and created_by=(select auth.uid()));
create policy child_profiles_update on public.child_profiles for update to authenticated using(private.is_member(household_id)) with check(private.is_member(household_id));
create policy child_profiles_delete on public.child_profiles for delete to authenticated using(private.is_member(household_id));
grant select,insert,update,delete on public.child_profiles to authenticated;
alter table public.child_expenses enable row level security;
create policy child_expenses_read on public.child_expenses for select to authenticated using(private.is_member(household_id));
create policy child_expenses_insert on public.child_expenses for insert to authenticated with check(private.is_member(household_id) and created_by=(select auth.uid()) and exists(select 1 from public.household_members m where m.household_id=child_expenses.household_id and m.user_id=child_expenses.paid_by));
create policy child_expenses_update on public.child_expenses for update to authenticated using(private.is_member(household_id)) with check(private.is_member(household_id) and exists(select 1 from public.household_members m where m.household_id=child_expenses.household_id and m.user_id=child_expenses.paid_by));
create policy child_expenses_delete on public.child_expenses for delete to authenticated using(private.is_member(household_id));
grant select,insert,update,delete on public.child_expenses to authenticated;
create table if not exists public.menstrual_logs (
 id uuid primary key default gen_random_uuid(),owner_id uuid not null references public.profiles(id) on delete cascade,
 period_start date not null,period_end date,flow text not null default 'medium' check(flow in ('spotting','light','medium','heavy')),
 symptoms text[] not null default '{}'::text[],mood text,energy smallint check(energy between 1 and 5),notes text,
 created_at timestamptz not null default now(),updated_at timestamptz not null default now(),
 constraint menstrual_logs_date_order check(period_end is null or period_end>=period_start),
 constraint menstrual_logs_owner_start_unique unique(owner_id,period_start)
);
create index if not exists menstrual_logs_owner_start_idx on public.menstrual_logs(owner_id,period_start desc);
alter table public.menstrual_logs enable row level security;
create policy menstrual_logs_owner_read on public.menstrual_logs for select to authenticated using(owner_id=(select auth.uid()));
create policy menstrual_logs_owner_insert on public.menstrual_logs for insert to authenticated with check(owner_id=(select auth.uid()));
create policy menstrual_logs_owner_update on public.menstrual_logs for update to authenticated using(owner_id=(select auth.uid())) with check(owner_id=(select auth.uid()));
create policy menstrual_logs_owner_delete on public.menstrual_logs for delete to authenticated using(owner_id=(select auth.uid()));
grant select,insert,update,delete on public.menstrual_logs to authenticated;
do $$ begin
 if exists(select 1 from pg_publication where pubname='supabase_realtime') then
  if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='child_profiles') then alter publication supabase_realtime add table public.child_profiles; end if;
  if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='child_expenses') then alter publication supabase_realtime add table public.child_expenses; end if;
 end if;
end $$;