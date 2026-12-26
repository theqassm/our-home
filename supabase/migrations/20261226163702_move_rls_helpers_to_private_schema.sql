-- Move RLS helper functions out of the exposed public API schema.
create schema private;
revoke all on schema private from public, anon, authenticated;
grant usage on schema private to authenticated;

alter function public.in_house(uuid, uuid) set schema private;
alter function public.is_member(uuid) set schema private;

revoke all on function private.in_house(uuid, uuid) from public, anon;
revoke all on function private.is_member(uuid) from public, anon;
grant execute on function private.in_house(uuid, uuid) to authenticated;
grant execute on function private.is_member(uuid) to authenticated;

-- Keep the record guard's membership check using the private helper.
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
    select owner_id into p_owner from public.savings_goals where id=new.goal_id and household_id=new.household_id;
    new.owner_id:=p_owner;
  elsif tg_table_name='chore_completions' then
    select owner_id into p_owner from public.chores where id=new.chore_id and household_id=new.household_id;
    new.owner_id:=p_owner;
  end if;
  j:=to_jsonb(new);
  foreach k in array array['owner_id','responsible','assignee','person_id','contributor','done_by'] loop
    if not private.in_house(new.household_id,(j->>k)::uuid) then raise exception '% is not in this household',k; end if;
  end loop;
  return new;
end $$;

revoke execute on function public.guard_record() from public, anon, authenticated;
revoke execute on function public.guard_transaction() from public, anon, authenticated;
revoke execute on function public.log_activity() from public, anon, authenticated;
revoke execute on function public.rls_auto_enable() from public, anon, authenticated;
