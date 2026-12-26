-- Restrict execution of internal SECURITY DEFINER functions.
-- RLS helper functions remain callable by signed-in users; trigger functions are
-- invoked by PostgreSQL triggers and do not need direct client EXECUTE grants.
revoke execute on function public.in_house(uuid, uuid) from public, anon;
revoke execute on function public.is_member(uuid) from public, anon;
grant execute on function public.in_house(uuid, uuid) to authenticated;
grant execute on function public.is_member(uuid) to authenticated;

revoke execute on function public.guard_record() from public, anon, authenticated;
revoke execute on function public.guard_transaction() from public, anon, authenticated;
revoke execute on function public.log_activity() from public, anon, authenticated;
revoke execute on function public.rls_auto_enable() from public, anon, authenticated;
