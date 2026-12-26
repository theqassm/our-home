create or replace function private.has_plan(p_household_id uuid,p_min_plan text)
returns boolean language sql stable security definer set search_path=public,private,pg_temp as $$
 select coalesce(exists(select 1 from public.subscriptions s where s.household_id=p_household_id
 and (s.is_comped or s.status='active' or (s.status='trialing' and s.trial_ends_at>now()))
 and case p_min_plan when 'premium' then s.plan in ('premium','couple','family') when 'couple' then s.plan in ('couple','family') when 'family' then s.plan='family' else false end),false);
$$;
revoke all on function private.has_plan(uuid,text) from public,anon;
grant execute on function private.has_plan(uuid,text) to authenticated;
create or replace function private.user_has_plan(p_user_id uuid,p_min_plan text)
returns boolean language sql stable security definer set search_path=public,private,pg_temp as $$
 select coalesce(p_user_id=auth.uid() and exists(select 1 from public.household_members m where m.user_id=p_user_id and private.has_plan(m.household_id,p_min_plan)),false);
$$;
revoke all on function private.user_has_plan(uuid,text) from public,anon;
grant execute on function private.user_has_plan(uuid,text) to authenticated;
drop policy if exists child_profiles_insert on public.child_profiles;
create policy child_profiles_insert on public.child_profiles for insert to authenticated with check(private.is_member(household_id) and created_by=(select auth.uid()) and private.has_plan(household_id,'family'));
drop policy if exists child_profiles_update on public.child_profiles;
create policy child_profiles_update on public.child_profiles for update to authenticated using(private.is_member(household_id) and private.has_plan(household_id,'family')) with check(private.is_member(household_id) and private.has_plan(household_id,'family'));
drop policy if exists child_profiles_delete on public.child_profiles;
create policy child_profiles_delete on public.child_profiles for delete to authenticated using(private.is_member(household_id) and private.has_plan(household_id,'family'));
drop policy if exists child_expenses_insert on public.child_expenses;
create policy child_expenses_insert on public.child_expenses for insert to authenticated with check(private.is_member(household_id) and private.has_plan(household_id,'family') and created_by=(select auth.uid()) and exists(select 1 from public.household_members m where m.household_id=child_expenses.household_id and m.user_id=child_expenses.paid_by));
drop policy if exists child_expenses_update on public.child_expenses;
create policy child_expenses_update on public.child_expenses for update to authenticated using(private.is_member(household_id) and private.has_plan(household_id,'family')) with check(private.is_member(household_id) and private.has_plan(household_id,'family') and exists(select 1 from public.household_members m where m.household_id=child_expenses.household_id and m.user_id=child_expenses.paid_by));
drop policy if exists child_expenses_delete on public.child_expenses;
create policy child_expenses_delete on public.child_expenses for delete to authenticated using(private.is_member(household_id) and private.has_plan(household_id,'family'));
drop policy if exists menstrual_logs_owner_insert on public.menstrual_logs;
create policy menstrual_logs_owner_insert on public.menstrual_logs for insert to authenticated with check(owner_id=(select auth.uid()) and private.user_has_plan(owner_id,'premium'));
drop policy if exists menstrual_logs_owner_update on public.menstrual_logs;
create policy menstrual_logs_owner_update on public.menstrual_logs for update to authenticated using(owner_id=(select auth.uid()) and private.user_has_plan(owner_id,'premium')) with check(owner_id=(select auth.uid()) and private.user_has_plan(owner_id,'premium'));
drop policy if exists menstrual_logs_owner_delete on public.menstrual_logs;
create policy menstrual_logs_owner_delete on public.menstrual_logs for delete to authenticated using(owner_id=(select auth.uid()) and private.user_has_plan(owner_id,'premium'));
