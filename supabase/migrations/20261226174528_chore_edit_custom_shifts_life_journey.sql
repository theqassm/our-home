alter table public.schedules add column if not exists shift_name text;
create table if not exists public.shift_templates (
 id uuid primary key default gen_random_uuid(), household_id uuid not null references public.households(id) on delete cascade,
 owner_id uuid not null references public.profiles(id) on delete cascade, name text not null,
 start_time time not null, end_time time not null, break_minutes integer not null default 0 check (break_minutes>=0),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 constraint shift_templates_name_not_blank check (length(trim(name))>0),
 constraint shift_templates_time_order check (end_time>start_time)
);
create unique index if not exists shift_templates_owner_name_idx on public.shift_templates(owner_id,lower(name));
create index if not exists shift_templates_household_owner_idx on public.shift_templates(household_id,owner_id);
alter table public.shift_templates enable row level security;
create policy shift_templates_select_own on public.shift_templates for select to authenticated using (private.is_member(household_id) and owner_id=(select auth.uid()));
create policy shift_templates_insert_own on public.shift_templates for insert to authenticated with check (private.is_member(household_id) and owner_id=(select auth.uid()));
create policy shift_templates_update_own on public.shift_templates for update to authenticated using (private.is_member(household_id) and owner_id=(select auth.uid())) with check (private.is_member(household_id) and owner_id=(select auth.uid()));
create policy shift_templates_delete_own on public.shift_templates for delete to authenticated using (private.is_member(household_id) and owner_id=(select auth.uid()));
grant select,insert,update,delete on public.shift_templates to authenticated;
create table if not exists public.life_milestones (
 id uuid primary key default gen_random_uuid(), household_id uuid not null references public.households(id) on delete cascade,
 title text not null, milestone_type text not null default 'custom', milestone_date date not null,
 is_recurring boolean not null default false, notes text, created_by uuid not null references public.profiles(id),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 constraint life_milestones_title_not_blank check (length(trim(title))>0)
);
create index if not exists life_milestones_household_date_idx on public.life_milestones(household_id,milestone_date);
create index if not exists life_milestones_household_type_idx on public.life_milestones(household_id,milestone_type);
alter table public.life_milestones enable row level security;
create policy life_milestones_household_read on public.life_milestones for select to authenticated using (private.is_member(household_id));
create policy life_milestones_household_insert on public.life_milestones for insert to authenticated with check (private.is_member(household_id));
create policy life_milestones_household_update on public.life_milestones for update to authenticated using (private.is_member(household_id)) with check (private.is_member(household_id));
create policy life_milestones_household_delete on public.life_milestones for delete to authenticated using (private.is_member(household_id));
grant select,insert,update,delete on public.life_milestones to authenticated;
create trigger notify_household_change after insert or update or delete on public.life_milestones for each row execute function private.notify_household_change();
insert into public.life_milestones(household_id,title,milestone_type,milestone_date,is_recurring,created_by)
select h.id,'Our wedding day','marriage','2025-10-03',true,p.id from public.households h join public.profiles p on p.person='Iman'
where h.name='Our Home' and not exists(select 1 from public.life_milestones m where m.household_id=h.id and m.milestone_type='marriage');
insert into public.life_milestones(household_id,title,milestone_type,milestone_date,is_recurring,created_by)
select h.id,'Iman’s birthday','birthday','1998-10-09',true,p.id from public.households h join public.profiles p on p.person='Iman'
where h.name='Our Home' and not exists(select 1 from public.life_milestones m where m.household_id=h.id and m.title='Iman’s birthday');
insert into public.life_milestones(household_id,title,milestone_type,milestone_date,is_recurring,created_by)
select h.id,'Haiydar’s birthday','birthday','2002-09-13',true,p.id from public.households h join public.profiles p on p.person='Iman'
where h.name='Our Home' and not exists(select 1 from public.life_milestones m where m.household_id=h.id and m.title='Haiydar’s birthday');
insert into public.life_milestones(household_id,title,milestone_type,milestone_date,is_recurring,created_by)
select h.id,'Our little one’s birthday','birthday','2026-01-01',true,p.id from public.households h join public.profiles p on p.person='Iman'
where h.name='Our Home' and not exists(select 1 from public.life_milestones m where m.household_id=h.id and m.title='Our little one’s birthday');
