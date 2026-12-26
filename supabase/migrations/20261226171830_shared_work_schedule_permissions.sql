-- Shared household work calendar: either member may add, edit or remove shifts for either person.
drop policy if exists add on public.schedules;
create policy add on public.schedules for insert to authenticated with check (private.is_member(household_id));
drop policy if exists change on public.schedules;
create policy change on public.schedules for update to authenticated using (private.is_member(household_id)) with check (private.is_member(household_id));
drop policy if exists remove on public.schedules;
create policy remove on public.schedules for delete to authenticated using (private.is_member(household_id));
