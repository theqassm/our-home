-- Our Home: safely link two existing one-person households.
-- Run once in Supabase SQL Editor after 001_schema.sql and 002_security.sql.

-- Composite household-scoped foreign keys must be deferred while a household is merged.
-- This lets parent and child rows move together inside one transaction without breaking references.
do $defer$
declare c record;
begin
  for c in
    select conrelid::regclass as table_name, conname
    from pg_catalog.pg_constraint
    where contype='f'
      and connamespace='public'::regnamespace
      and pg_catalog.array_length(conkey,1)>1
      and not condeferrable
  loop
    execute pg_catalog.format('alter table %s alter constraint %I deferrable initially deferred',c.table_name,c.conname);
  end loop;
end $defer$;

create table if not exists public.household_link_invites (
  id uuid primary key default pg_catalog.gen_random_uuid(),
  household_id uuid not null references public.households(id) on delete cascade,
  inviter_id uuid not null references public.profiles(id) on delete cascade,
  code text not null unique,
  expires_at timestamptz not null,
  accepted_by uuid references public.profiles(id),
  accepted_at timestamptz,
  created_at timestamptz not null default now()
);

do $pub$
begin
  if exists(select 1 from pg_catalog.pg_publication where pubname='supabase_realtime')
     and not exists(select 1 from pg_catalog.pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='household_members') then
    alter publication supabase_realtime add table public.household_members;
  end if;
end $pub$;

alter table public.household_link_invites enable row level security;
revoke all on table public.household_link_invites from anon, authenticated;

-- Permit household_id changes only inside the verified, one-time linking RPC.
-- Preserve the original updated_at timestamps while moving existing records.
create or replace function public.guard_record() returns trigger
language plpgsql security definer set search_path='' as $$
declare j jsonb; p_owner uuid; k text; linking boolean;
begin
  linking := coalesce(current_setting('our_home.allow_household_link', true),'') = 'on';
  if tg_op='UPDATE' then
    if (new.household_id<>old.household_id and not linking) or new.id<>old.id then
      raise exception 'id and household cannot change';
    end if;
    if old.owner_id is null and new.owner_id is not null then
      raise exception 'a shared record cannot become personal';
    end if;
    new.created_by:=old.created_by;
    new.created_at:=old.created_at;
  else
    new.created_by:=auth.uid();
  end if;
  if linking and tg_op='UPDATE' then
    new.updated_at:=old.updated_at;
  else
    new.updated_at:=now();
  end if;
  if tg_table_name='savings_transactions' then
    select owner_id into p_owner from public.savings_goals where id=new.goal_id and household_id=new.household_id;
    new.owner_id:=p_owner;
  elsif tg_table_name='chore_completions' then
    select owner_id into p_owner from public.chores where id=new.chore_id and household_id=new.household_id;
    new.owner_id:=p_owner;
  end if;
  j:=to_jsonb(new);
  foreach k in array array['owner_id','responsible','assignee','person_id','contributor','done_by'] loop
    if not public.in_house(new.household_id,(j->>k)::uuid) then
      raise exception '% is not in this household',k;
    end if;
  end loop;
  return new;
end $$;

create or replace function public.create_household_link_invite()
returns text
language plpgsql
security definer
set search_path=''
as $$
declare
  v_user uuid := auth.uid();
  v_house uuid;
  v_count integer;
  v_code text;
begin
  if v_user is null then raise exception 'Please log in first.'; end if;

  select household_id into v_house
  from public.household_members where user_id=v_user;

  if v_house is null then raise exception 'Your account is not linked to a household.'; end if;

  select count(*) into v_count
  from public.household_members where household_id=v_house;

  if v_count<>1 then raise exception 'This household already has another member.'; end if;

  delete from public.household_link_invites
  where inviter_id=v_user and accepted_at is null;

  v_code := pg_catalog.upper(pg_catalog.replace(pg_catalog.gen_random_uuid()::text,'-',''));

  insert into public.household_link_invites(household_id,inviter_id,code,expires_at)
  values(v_house,v_user,v_code,now()+interval '24 hours');

  return v_code;
end $$;

create or replace function public.accept_household_link_invite(p_code text)
returns void
language plpgsql
security definer
set search_path=''
as $$
declare
  v_user uuid := auth.uid();
  v_invite public.household_link_invites%rowtype;
  v_target uuid;
  v_source uuid;
  v_target_count integer;
  v_source_count integer;
  v_inviter_person text;
  v_acceptor_person text;
begin
  if v_user is null then raise exception 'Please log in first.'; end if;
  if p_code is null or pg_catalog.length(pg_catalog.btrim(p_code))<12 then
    raise exception 'Enter the full invitation code.';
  end if;

  select * into v_invite
  from public.household_link_invites
  where code=pg_catalog.upper(pg_catalog.btrim(p_code))
    and accepted_at is null and expires_at>now()
  for update;

  if not found then raise exception 'That invitation is invalid, expired or already used.'; end if;
  if v_invite.inviter_id=v_user then raise exception 'You cannot accept your own invitation.'; end if;

  select household_id into v_target
  from public.household_members where user_id=v_invite.inviter_id;

  if v_target is null or v_target<>v_invite.household_id then
    raise exception 'The invitation owner is no longer in that household.';
  end if;

  select household_id into v_source
  from public.household_members where user_id=v_user;

  if v_source is null then raise exception 'Your account is not linked to a household.'; end if;
  if v_source=v_target then raise exception 'Your accounts are already in the same household.'; end if;

  select count(*) into v_target_count from public.household_members where household_id=v_target;
  select count(*) into v_source_count from public.household_members where household_id=v_source;

  if v_target_count<>1 or v_source_count<>1 then
    raise exception 'For safety, linking is only available when each account is in its own one-person household.';
  end if;

  select person into v_inviter_person from public.profiles where id=v_invite.inviter_id;
  select person into v_acceptor_person from public.profiles where id=v_user;

  if v_inviter_person is null or v_acceptor_person is null or v_inviter_person=v_acceptor_person then
    raise exception 'The two accounts must have different household profiles.';
  end if;

  -- Move membership first so ownership checks can validate both people in the destination household.
  perform pg_catalog.set_config('our_home.allow_household_link','on',true);
  set constraints all deferred;

  delete from public.household_members
  where household_id=v_source and user_id=v_user;

  insert into public.household_members(household_id,user_id)
  values(v_target,v_user);

  -- Move parent records before records with household-scoped foreign keys.
  update public.categories set household_id=v_target where household_id=v_source;
  update public.financial_accounts set household_id=v_target where household_id=v_source;
  update public.bills set household_id=v_target where household_id=v_source;
  update public.debts set household_id=v_target where household_id=v_source;
  update public.savings_goals set household_id=v_target where household_id=v_source;
  update public.chores set household_id=v_target where household_id=v_source;
  update public.recurring_shift_rules set household_id=v_target where household_id=v_source;
  update public.calendar_events set household_id=v_target where household_id=v_source;
  update public.schedules set household_id=v_target where household_id=v_source;
  update public.budgets set household_id=v_target where household_id=v_source;
  update public.transactions set household_id=v_target where household_id=v_source;
  update public.savings_transactions set household_id=v_target where household_id=v_source;
  update public.chore_completions set household_id=v_target where household_id=v_source;
  update public.reminders set household_id=v_target where household_id=v_source;
  update public.notifications set household_id=v_target where household_id=v_source;
  update public.health_entries set household_id=v_target where household_id=v_source;
  update public.activity_logs set household_id=v_target where household_id=v_source;

  update public.household_link_invites
  set accepted_by=v_user, accepted_at=now()
  where id=v_invite.id;

  delete from public.households where id=v_source;
end $$;

revoke all on function public.create_household_link_invite() from public, anon;
revoke all on function public.accept_household_link_invite(text) from public, anon;
grant execute on function public.create_household_link_invite() to authenticated;
grant execute on function public.accept_household_link_invite(text) to authenticated;
