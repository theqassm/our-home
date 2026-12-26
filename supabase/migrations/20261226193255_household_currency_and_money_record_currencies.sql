ALTER TABLE public.households ADD COLUMN IF NOT EXISTS currency text NOT NULL DEFAULT 'USD';
UPDATE public.households h
SET currency = COALESCE((SELECT p.currency FROM public.profiles p WHERE p.id = h.created_by), 'USD')
WHERE h.currency = 'USD';

ALTER TABLE public.bills ADD COLUMN IF NOT EXISTS currency text NOT NULL DEFAULT 'USD';
ALTER TABLE public.debts ADD COLUMN IF NOT EXISTS currency text NOT NULL DEFAULT 'USD';
ALTER TABLE public.savings_goals ADD COLUMN IF NOT EXISTS currency text NOT NULL DEFAULT 'USD';
ALTER TABLE public.savings_transactions ADD COLUMN IF NOT EXISTS currency text NOT NULL DEFAULT 'USD';
ALTER TABLE public.budgets ADD COLUMN IF NOT EXISTS currency text NOT NULL DEFAULT 'USD';
ALTER TABLE public.date_plans ADD COLUMN IF NOT EXISTS currency text NOT NULL DEFAULT 'USD';
ALTER TABLE public.work_bookings ADD COLUMN IF NOT EXISTS currency text NOT NULL DEFAULT 'USD';

UPDATE public.bills b SET currency = COALESCE((SELECT p.currency FROM public.profiles p WHERE p.id = COALESCE(b.owner_id,b.created_by)), (SELECT h.currency FROM public.households h WHERE h.id=b.household_id), 'USD');
UPDATE public.debts d SET currency = COALESCE((SELECT p.currency FROM public.profiles p WHERE p.id = COALESCE(d.owner_id,d.created_by)), (SELECT h.currency FROM public.households h WHERE h.id=d.household_id), 'USD');
UPDATE public.savings_goals g SET currency = COALESCE((SELECT p.currency FROM public.profiles p WHERE p.id = COALESCE(g.owner_id,g.created_by)), (SELECT h.currency FROM public.households h WHERE h.id=g.household_id), 'USD');
UPDATE public.savings_transactions s SET currency = COALESCE((SELECT p.currency FROM public.profiles p WHERE p.id = COALESCE(s.owner_id,s.created_by,s.contributor)), (SELECT h.currency FROM public.households h WHERE h.id=s.household_id), 'USD');
UPDATE public.budgets b SET currency = COALESCE((SELECT p.currency FROM public.profiles p WHERE p.id = COALESCE(b.owner_id,b.created_by)), (SELECT h.currency FROM public.households h WHERE h.id=b.household_id), 'USD');
UPDATE public.date_plans d SET currency = COALESCE((SELECT p.currency FROM public.profiles p WHERE p.id = d.created_by), (SELECT h.currency FROM public.households h WHERE h.id=d.household_id), 'USD');
UPDATE public.work_bookings w SET currency = COALESCE((SELECT p.currency FROM public.profiles p WHERE p.id = w.owner_id), (SELECT h.currency FROM public.households h WHERE h.id=w.household_id), 'USD');
UPDATE public.child_expenses e SET currency = COALESCE((SELECT p.currency FROM public.profiles p WHERE p.id = e.created_by), (SELECT h.currency FROM public.households h WHERE h.id=e.household_id), 'USD');

ALTER TABLE public.bills ALTER COLUMN currency SET DEFAULT 'USD';
ALTER TABLE public.debts ALTER COLUMN currency SET DEFAULT 'USD';
ALTER TABLE public.savings_goals ALTER COLUMN currency SET DEFAULT 'USD';
ALTER TABLE public.savings_transactions ALTER COLUMN currency SET DEFAULT 'USD';
ALTER TABLE public.budgets ALTER COLUMN currency SET DEFAULT 'USD';
ALTER TABLE public.date_plans ALTER COLUMN currency SET DEFAULT 'USD';
ALTER TABLE public.work_bookings ALTER COLUMN currency SET DEFAULT 'USD';
ALTER TABLE public.child_expenses ALTER COLUMN currency SET DEFAULT 'USD';
ALTER TABLE public.transactions ALTER COLUMN currency SET DEFAULT 'USD';
ALTER TABLE public.financial_accounts ALTER COLUMN currency SET DEFAULT 'USD';

CREATE OR REPLACE FUNCTION public.set_household_currency(p_household_id uuid, p_currency text)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_currency text := upper(coalesce(p_currency, ''));
BEGIN
  IF auth.uid() IS NULL OR NOT private.is_member(p_household_id) THEN
    RAISE EXCEPTION 'You are not a member of this household.';
  END IF;
  IF v_currency NOT IN ('USD','MYR','SGD','GBP','EUR','AUD','NZD','CAD','CNY','JPY','HKD','TWD','KRW','INR','IDR','THB','PHP','VND','BND','PKR','BDT','LKR','AED','SAR','QAR','KWD','TRY','CHF','ZAR','NGN','KES','EGP','BRL','MXN','ARS','CLP','COP','PEN','PLN','SEK','NOK','DKK','CZK','HUF','ILS','UAH','RUB') THEN
    RAISE EXCEPTION 'Unsupported currency.';
  END IF;
  UPDATE public.households SET currency = v_currency WHERE id = p_household_id;
END;
$$;
REVOKE ALL ON FUNCTION public.set_household_currency(uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_household_currency(uuid,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.handle_new_user_workspace()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_display_name text;
  v_workspace_name text;
  v_workspace_type text;
  v_plan text;
  v_household_id uuid;
  v_currency text;
  v_invite public.workspace_invitations%rowtype;
  v_invite_token text;
begin
  v_display_name := left(coalesce(nullif(trim(new.raw_user_meta_data->>'display_name'), ''), split_part(coalesce(new.email, 'Member'), '@', 1), 'Member'), 40);
  v_currency := upper(coalesce(nullif(trim(new.raw_user_meta_data->>'currency'), ''), 'USD'));
  if v_currency not in ('USD','MYR','SGD','GBP','EUR','AUD','NZD','CAD','CNY','JPY','HKD','TWD','KRW','INR','IDR','THB','PHP','VND','BND','PKR','BDT','LKR','AED','SAR','QAR','KWD','TRY','CHF','ZAR','NGN','KES','EGP','BRL','MXN','ARS','CLP','COP','PEN','PLN','SEK','NOK','DKK','CZK','HUF','ILS','UAH','RUB') then
    v_currency := 'USD';
  end if;
  insert into public.profiles(id, person, display_name, currency, date_format, home_layout, preferences)
  values (new.id, v_display_name, v_display_name, v_currency, 'en-GB', 'Cards', '{}'::jsonb)
  on conflict (id) do nothing;

  v_invite_token := new.raw_user_meta_data->>'invite_token';
  if v_invite_token is not null and v_invite_token ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    select * into v_invite from public.workspace_invitations
    where token=v_invite_token::uuid and accepted_at is null and revoked_at is null and expires_at>now()
    for update;
    if not found then raise exception 'This invitation is invalid, expired or already used.'; end if;
    if v_invite.created_by=new.id then raise exception 'You cannot accept your own invitation.'; end if;
    if v_invite.invited_email is not null and v_invite.invited_email<>lower(coalesce(new.email,'')) then
      raise exception 'This invitation was sent to a different email address.';
    end if;
    insert into public.household_members(household_id,user_id)
    values(v_invite.household_id,new.id)
    on conflict do nothing;
    update public.households set workspace_type='couple' where id=v_invite.household_id and workspace_type='solo';
    update public.workspace_invitations set accepted_by=new.id,accepted_at=now() where id=v_invite.id;
    return new;
  elsif v_invite_token is not null then
    raise exception 'The invitation link is not valid.';
  end if;

  v_workspace_type := coalesce(new.raw_user_meta_data->>'workspace_type', 'solo');
  if v_workspace_type not in ('solo','couple','family') then v_workspace_type := 'solo'; end if;
  v_workspace_name := left(coalesce(nullif(trim(new.raw_user_meta_data->>'workspace_name'), ''),
    case v_workspace_type when 'couple' then 'Our Space' when 'family' then 'Our Family' else 'My Space' end), 80);
  v_plan := case v_workspace_type when 'couple' then 'couple' when 'family' then 'family' else 'premium' end;
  insert into public.households(name, workspace_type, created_by, currency)
  values (v_workspace_name, v_workspace_type, new.id, v_currency)
  returning id into v_household_id;
  insert into public.household_members(household_id, user_id)
  values (v_household_id, new.id)
  on conflict do nothing;
  insert into public.subscriptions(household_id, plan, status, billing_interval, trial_starts_at, trial_ends_at)
  values (v_household_id, v_plan, 'trialing', 'none', now(), now() + interval '14 days');
  return new;
end;
$function$;