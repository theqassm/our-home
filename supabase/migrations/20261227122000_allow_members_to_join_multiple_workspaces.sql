alter table public.household_members drop constraint if exists household_members_user_id_key;
create index if not exists household_members_user_id_idx on public.household_members(user_id);
