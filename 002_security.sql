-- Permissions (Row Level Security), guard rules and activity history.
create or replace function public.is_member(h uuid) returns boolean
language sql stable security definer set search_path='' as
$$ select exists(select 1 from public.household_members m where m.household_id=h and m.user_id=auth.uid()) $$;

create or replace function public.in_house(h uuid, u uuid) returns boolean
language sql stable security definer set search_path='' as
$$ select u is null or exists(select 1 from public.household_members m where m.household_id=h and m.user_id=u) $$;

create or replace function public.guard_record() returns trigger
language plpgsql security definer set search_path='' as $$
declare j jsonb; p_owner uuid; k text;
begin
  if tg_op='UPDATE' then
    if new.household_id<>old.household_id or new.id<>old.id then raise exception 'id and household cannot change'; end if;
    if old.owner_id is null and new.owner_id is not null then raise exception 'a shared record cannot become personal'; end if;
    new.created_by:=old.created_by; new.created_at:=old.created_at;
  else
    new.created_by:=auth.uid();
  end if;
  new.updated_at:=now();
  if tg_table_name='savings_transactions' then
    select owner_id into p_owner from public.savings_goals where id=new.goal_id and household_id=new.household_id; new.owner_id:=p_owner;
  elsif tg_table_name='chore_completions' then
    select owner_id into p_owner from public.chores where id=new.chore_id and household_id=new.household_id; new.owner_id:=p_owner;
  end if;
  j:=to_jsonb(new);
  foreach k in array array['owner_id','responsible','assignee','person_id','contributor','done_by'] loop
    if not public.in_house(new.household_id,(j->>k)::uuid) then raise exception '% is not in this household',k; end if;
  end loop;
  return new;
end $$;

-- You may only move money through your own or a shared account, so nobody can change the other's balance.
create or replace function public.guard_transaction() returns trigger
language plpgsql security definer set search_path='' as $$
begin
  if new.owner_id is null and new.scope<>'shared' then raise exception 'a record without an owner must be shared'; end if;
  if exists(select 1 from public.financial_accounts a where a.id in (new.account_id,new.to_account_id)
            and a.owner_id is not null and a.owner_id is distinct from new.owner_id) then
    raise exception 'a personal account can only be used by its owner''s own records';
  end if;
  return new;
end $$;

create or replace function public.log_activity() returns trigger
language plpgsql security definer set search_path='' as $$
declare o jsonb:=case when tg_op<>'INSERT' then to_jsonb(old) end; n jsonb:=case when tg_op<>'DELETE' then to_jsonb(new) end;
begin
  -- skip when the whole household is being removed
  if exists(select 1 from public.households where id=(coalesce(n,o)->>'household_id')::uuid) then
    insert into public.activity_logs(household_id,actor_id,action,table_name,record_id,old_value,new_value)
    values((coalesce(n,o)->>'household_id')::uuid, auth.uid(), lower(tg_op), tg_table_name, (coalesce(n,o)->>'id')::uuid, o, n);
  end if;
  return null;
end $$;

do $$
declare t text;
begin
 foreach t in array array['households','profiles','household_members','categories','financial_accounts','bills','debts','savings_goals','chores',
   'recurring_shift_rules','calendar_events','schedules','budgets','transactions','savings_transactions','chore_completions',
   'reminders','notifications','health_entries','activity_logs'] loop
   execute format('alter table public.%I enable row level security', t);
   execute format('revoke all on public.%I from anon, authenticated', t);
   execute format('grant select on public.%I to authenticated', t);
 end loop;

 -- shared / personal records
 foreach t in array array['categories','financial_accounts','bills','debts','savings_goals','chores','recurring_shift_rules','calendar_events',
   'schedules','budgets','transactions','savings_transactions','chore_completions'] loop
   execute format('grant insert, update, delete on public.%I to authenticated', t);
   execute format('create policy read on public.%I for select to authenticated using (public.is_member(household_id))', t);
   execute format('create policy add on public.%I for insert to authenticated with check (public.is_member(household_id) and (owner_id is null or owner_id=(select auth.uid())))', t);
   execute format('create policy change on public.%I for update to authenticated using (public.is_member(household_id) and (owner_id is null or owner_id=(select auth.uid()))) with check (public.is_member(household_id) and (owner_id is null or owner_id=(select auth.uid())))', t);
   execute format('create policy remove on public.%I for delete to authenticated using (public.is_member(household_id) and (owner_id is null or owner_id=(select auth.uid())))', t);
   execute format('create trigger a_guard before insert or update on public.%I for each row execute function public.guard_record()', t);
   execute format('create trigger z_log after insert or update or delete on public.%I for each row execute function public.log_activity()', t);
 end loop;

 foreach t in array array['reminders','notifications'] loop
   execute format('grant insert, update, delete on public.%I to authenticated', t);
   execute format('create policy own on public.%I for all to authenticated using (user_id=(select auth.uid()) and public.is_member(household_id)) with check (user_id=(select auth.uid()) and public.is_member(household_id))', t);
 end loop;
end $$;
create trigger b_money before insert or update on public.transactions for each row execute function public.guard_transaction();

create policy read on public.households for select to authenticated using (public.is_member(id));
create policy read on public.household_members for select to authenticated using (public.is_member(household_id));
create policy read on public.profiles for select to authenticated using (id=(select auth.uid()) or exists(
  select 1 from public.household_members m where m.user_id=profiles.id and public.is_member(m.household_id)));
create policy change on public.profiles for update to authenticated using (id=(select auth.uid())) with check (id=(select auth.uid()));
grant update (display_name,currency,date_format,home_layout,preferences) on public.profiles to authenticated;

grant insert, update, delete on public.health_entries to authenticated;
create policy read on public.health_entries for select to authenticated using (public.is_member(household_id) and (owner_id=(select auth.uid()) or shared));
create policy own_add on public.health_entries for insert to authenticated with check (owner_id=(select auth.uid()) and public.is_member(household_id));
create policy own_change on public.health_entries for update to authenticated using (owner_id=(select auth.uid())) with check (owner_id=(select auth.uid()) and public.is_member(household_id));
create policy own_remove on public.health_entries for delete to authenticated using (owner_id=(select auth.uid()));

-- History can be read, never edited.
create policy read on public.activity_logs for select to authenticated using (public.is_member(household_id));

-- Live updates on both phones
do $$
declare t text;
begin
 if exists(select 1 from pg_publication where pubname='supabase_realtime') then
  foreach t in array array['calendar_events','schedules','transactions','chores','bills','savings_goals','savings_transactions','financial_accounts','activity_logs'] loop
   execute format('alter publication supabase_realtime add table public.%I', t);
  end loop;
 end if;
end $$;
