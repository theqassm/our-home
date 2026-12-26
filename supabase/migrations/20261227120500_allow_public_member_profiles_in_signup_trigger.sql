alter table public.profiles drop constraint if exists profiles_person_check;
alter table public.profiles add constraint profiles_person_check check (length(person) between 1 and 40);

create or replace function public.handle_new_user_workspace()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_display_name text;
  v_workspace_name text;
  v_workspace_type text;
  v_plan text;
  v_household_id uuid;
begin
  v_display_name := left(coalesce(nullif(trim(new.raw_user_meta_data->>'display_name'), ''), split_part(coalesce(new.email, 'Member'), '@', 1), 'Member'), 40);
  v_workspace_type := coalesce(new.raw_user_meta_data->>'workspace_type', 'solo');
  if v_workspace_type not in ('solo','couple','family') then
    v_workspace_type := 'solo';
  end if;
  v_workspace_name := left(coalesce(nullif(trim(new.raw_user_meta_data->>'workspace_name'), ''),
    case v_workspace_type when 'couple' then 'Our Space' when 'family' then 'Our Family' else 'My Space' end), 80);
  v_plan := case v_workspace_type when 'couple' then 'couple' when 'family' then 'family' else 'premium' end;

  insert into public.profiles(id, person, display_name, currency, date_format, home_layout, preferences)
  values (new.id, v_display_name, v_display_name, 'MYR', 'en-GB', 'Cards', '{}'::jsonb)
  on conflict (id) do nothing;

  insert into public.households(name, workspace_type, created_by)
  values (v_workspace_name, v_workspace_type, new.id)
  returning id into v_household_id;

  insert into public.household_members(household_id, user_id)
  values (v_household_id, new.id)
  on conflict do nothing;

  insert into public.subscriptions(household_id, plan, status, billing_interval, trial_starts_at, trial_ends_at)
  values (v_household_id, v_plan, 'trialing', 'none', now(), now() + interval '14 days');

  return new;
end;
$$;

revoke all on function public.handle_new_user_workspace() from public, anon, authenticated;