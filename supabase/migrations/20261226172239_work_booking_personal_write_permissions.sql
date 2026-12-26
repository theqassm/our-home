-- Work and babysitting bookings are visible to both household members, but remain personal records.
drop policy if exists household_members_all on public.work_bookings;
drop policy if exists work_bookings_read on public.work_bookings;
drop policy if exists work_bookings_add_own on public.work_bookings;
drop policy if exists work_bookings_change_own on public.work_bookings;
drop policy if exists work_bookings_remove_own on public.work_bookings;
create policy work_bookings_read on public.work_bookings for select to authenticated using (private.is_member(household_id));
create policy work_bookings_add_own on public.work_bookings for insert to authenticated with check (private.is_member(household_id) and owner_id=(select auth.uid()));
create policy work_bookings_change_own on public.work_bookings for update to authenticated using (private.is_member(household_id) and owner_id=(select auth.uid())) with check (private.is_member(household_id) and owner_id=(select auth.uid()));
create policy work_bookings_remove_own on public.work_bookings for delete to authenticated using (private.is_member(household_id) and owner_id=(select auth.uid()));
