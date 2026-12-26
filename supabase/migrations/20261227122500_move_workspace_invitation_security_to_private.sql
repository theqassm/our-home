drop policy if exists workspace_invitations_block_direct_access on public.workspace_invitations;
create policy workspace_invitations_block_direct_access on public.workspace_invitations for all to authenticated using(false) with check(false);

create or replace function private.create_workspace_invitation_impl(p_household_id uuid,p_invited_email text default null)
returns uuid language plpgsql security definer set search_path=public,private,pg_temp as $$
declare v_token uuid;
begin
 if auth.uid() is null or not private.is_member(p_household_id) then raise exception 'You are not a member of this space.'; end if;
 insert into public.workspace_invitations(household_id,invited_email,created_by) values(p_household_id,nullif(lower(trim(p_invited_email)),''),auth.uid()) returning token into v_token;
 return v_token;
end;
$$;
revoke all on function private.create_workspace_invitation_impl(uuid,text) from public,anon;
grant execute on function private.create_workspace_invitation_impl(uuid,text) to authenticated;

create or replace function private.accept_workspace_invitation_impl(p_token uuid)
returns uuid language plpgsql security definer set search_path=public,private,pg_temp as $$
declare v_invite public.workspace_invitations%rowtype;v_email text;
begin
 if auth.uid() is null then raise exception 'Please log in first.'; end if;
 v_email:=lower(coalesce(auth.jwt()->>'email',''));
 select * into v_invite from public.workspace_invitations where token=p_token and accepted_at is null and revoked_at is null and expires_at>now() for update;
 if not found then raise exception 'This invitation is invalid, expired or already used.'; end if;
 if v_invite.created_by=auth.uid() then raise exception 'You cannot accept your own invitation.'; end if;
 if v_invite.invited_email is not null and v_invite.invited_email<>v_email then raise exception 'This invitation was sent to a different email address.'; end if;
 insert into public.household_members(household_id,user_id) values(v_invite.household_id,auth.uid()) on conflict do nothing;
 update public.households set workspace_type='couple' where id=v_invite.household_id and workspace_type='solo';
 update public.workspace_invitations set accepted_by=auth.uid(),accepted_at=now() where id=v_invite.id;
 return v_invite.household_id;
end;
$$;
revoke all on function private.accept_workspace_invitation_impl(uuid) from public,anon;
grant execute on function private.accept_workspace_invitation_impl(uuid) to authenticated;

create or replace function public.create_workspace_invitation(p_household_id uuid,p_invited_email text default null)
returns uuid language sql security invoker set search_path=public,private,pg_temp
as $$ select private.create_workspace_invitation_impl(p_household_id,p_invited_email) $$;
revoke all on function public.create_workspace_invitation(uuid,text) from public,anon;
grant execute on function public.create_workspace_invitation(uuid,text) to authenticated;

create or replace function public.accept_workspace_invitation(p_token uuid)
returns uuid language sql security invoker set search_path=public,private,pg_temp
as $$ select private.accept_workspace_invitation_impl(p_token) $$;
revoke all on function public.accept_workspace_invitation(uuid) from public,anon;
grant execute on function public.accept_workspace_invitation(uuid) to authenticated;