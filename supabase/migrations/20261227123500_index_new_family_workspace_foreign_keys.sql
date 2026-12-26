create index if not exists households_created_by_idx on public.households(created_by);
create index if not exists workspace_invitations_created_by_idx on public.workspace_invitations(created_by);
create index if not exists workspace_invitations_accepted_by_idx on public.workspace_invitations(accepted_by);
create index if not exists child_profiles_created_by_idx on public.child_profiles(created_by);
create index if not exists child_expenses_child_household_fk_idx on public.child_expenses(child_id,household_id);
create index if not exists child_expenses_paid_by_idx on public.child_expenses(paid_by);
create index if not exists child_expenses_created_by_idx on public.child_expenses(created_by);
