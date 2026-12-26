alter table public.subscriptions
  add column if not exists is_comped boolean not null default false;

insert into public.subscriptions(household_id, plan, status, billing_interval, is_comped)
select h.id, 'couple', 'active', 'lifetime', true
from public.households h
where h.name='Our Home'
  and not exists (select 1 from public.subscriptions s where s.household_id=h.id);