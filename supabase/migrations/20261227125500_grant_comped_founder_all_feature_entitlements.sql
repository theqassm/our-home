create or replace function private.has_plan(p_household_id uuid,p_min_plan text)
returns boolean language sql stable security definer set search_path=public,private,pg_temp as $$
 select coalesce(exists(select 1 from public.subscriptions s where s.household_id=p_household_id and
 (s.is_comped or ((s.status='active' or (s.status='trialing' and s.trial_ends_at>now())) and
 case p_min_plan when 'premium' then s.plan in ('premium','couple','family') when 'couple' then s.plan in ('couple','family') when 'family' then s.plan='family' else false end))),false);
$$;
revoke all on function private.has_plan(uuid,text) from public,anon;
grant execute on function private.has_plan(uuid,text) to authenticated;
