create table if not exists public.workspace_invitations (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.households(id) on delete cascade,
  token uuid not null unique default gen_random_uuid(),
  invited_email text,
  created_by uuid not null references public.profiles(id) on delete cascade,
  accepted_by uuid references public.profiles(id) on delete set null,
  expires_at timestamptz not null default (now() + interval '7 days'),
  accepted_at timestamptz,
  revoked_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists workspace_invitations_household_created_idx
  on public.workspace_invitations(household_id, created_at desc);
alter table public.workspace_invitations enable row level security;
revoke all on public.workspace_invitations from anon, authenticated;

create or replace function public.create_workspace_invitation(p_household_id uuid, p_invited_email text default null)
returns uuid
language plpgsql
security definer
set search_path = public, private, pg_temp
as $$
declare v_token uuid;
begin
  if auth.uid() is null or not private.is_member(p_household_id) then raise exception 'You are not a member of this space.'; end if;
  insert into public.workspace_invitations(household_id,invited_email,created_by)
  values(p_household_id,nullif(lower(trim(p_invited_email)),''),auth.uid())
  returning token into v_token;
  return v_token;
end;
$$;
revoke all on function public.create_workspace_invitation(uuid,text) from public, anon;
grant execute on function public.create_workspace_invitation(uuid,text) to authenticated;

create or replace function public.accept_workspace_invitation(p_token uuid)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare v_invite public.workspace_invitations%rowtype; v_email text;
begin
  if auth.uid() is null then raise exception 'Please log in first.'; end if;
  v_email := lower(coalesce(auth.jwt()->>'email',''));
  select * into v_invite from public.workspace_invitations
  where token=p_token and accepted_at is null and revoked_at is null and expires_at>now()
  for update;
  if not found then raise exception 'This invitation is invalid, expired or already used.'; end if;
  if v_invite.created_by=auth.uid() then raise exception 'You cannot accept your own invitation.'; end if;
  if v_invite.invited_email is not null and v_invite.invited_email<>v_email then raise exception 'This invitation was sent to a different email address.'; end if;
  insert into public.household_members(household_id,user_id) values(v_invite.household_id,auth.uid()) on conflict do nothing;
  update public.workspace_invitations set accepted_by=auth.uid(),accepted_at=now() where id=v_invite.id;
  return v_invite.household_id;
end;
$$;
revoke all on function public.accept_workspace_invitation(uuid) from public, anon;
grant execute on function public.accept_workspace_invitation(uuid) to authenticated;

create or replace function public.handle_new_user_workspace()
returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
declare
  v_display_name text; v_workspace_name text; v_workspace_type text; v_plan text; v_household_id uuid;
  v_invite public.workspace_invitations%rowtype; v_invite_token text;
begin
  v_display_name := left(coalesce(nullif(trim(new.raw_user_meta_data->>'display_name'),''),split_part(coalesce(new.email,'Member'),'@',1),'Member'),40);
  insert into public.profiles(id,person,display_name,currency,date_format,home_layout,preferences)
  values(new.id,v_display_name,v_display_name,'MYR','en-GB','Cards','{}'::jsonb) on conflict(id) do nothing;
  v_invite_token := new.raw_user_meta_data->>'invite_token';
  if v_invite_token is not null and v_invite_token ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    select * into v_invite from public.workspace_invitations where token=v_invite_token::uuid and accepted_at is null and revoked_at is null and expires_at>now() for update;
    if not found then raise exception 'This invitation is invalid, expired or already used.'; end if;
    if v_invite.created_by=new.id then raise exception 'You cannot accept your own invitation.'; end if;
    if v_invite.invited_email is not null and v_invite.invited_email<>lower(coalesce(new.email,'')) then raise exception 'This invitation was sent to a different email address.'; end if;
    insert into public.household_members(household_id,user_id) values(v_invite.household_id,new.id) on conflict do nothing;
    update public.workspace_invitations set accepted_by=new.id,accepted_at=now() where id=v_invite.id;
    return new;
  elsif v_invite_token is not null then raise exception 'The invitation link is not valid.';
  end if;
  v_workspace_type := coalesce(new.raw_user_meta_data->>'workspace_type','solo');
  if v_workspace_type not in ('solo','couple','family') then v_workspace_type := 'solo'; end if;
  v_workspace_name := left(coalesce(nullif(trim(new.raw_user_meta_data->>'workspace_name'),''),case v_workspace_type when 'couple' then 'Our Space' when 'family' then 'Our Family' else 'My Space' end),80);
  v_plan := case v_workspace_type when 'couple' then 'couple' when 'family' then 'family' else 'premium' end;
  insert into public.households(name,workspace_type,created_by) values(v_workspace_name,v_workspace_type,new.id) returning id into v_household_id;
  insert into public.household_members(household_id,user_id) values(v_household_id,new.id) on conflict do nothing;
  insert into public.subscriptions(household_id,plan,status,billing_interval,trial_starts_at,trial_ends_at)
  values(v_household_id,v_plan,'trialing','none',now(),now()+interval '14 days');
  return new;
end;
$$;
revoke all on function public.handle_new_user_workspace() from public,anon,authenticated;