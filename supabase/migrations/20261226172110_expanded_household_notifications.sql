-- Extend household notifications to recurring work patterns and budget changes.
create or replace function private.notify_household_change()
returns trigger language plpgsql security definer
set search_path = pg_catalog, public, private
as $$
declare h uuid; actor uuid; verb text; msg text;
begin
 if TG_OP='DELETE' then h:=OLD.household_id; else h:=NEW.household_id; end if;
 actor:=auth.uid();
 if h is null or actor is null or not private.is_member(h) then
  if TG_OP='DELETE' then return OLD; else return NEW; end if;
 end if;
 verb:=case TG_OP when 'INSERT' then 'added' when 'UPDATE' then 'updated' else 'removed' end;
 msg:=case TG_TABLE_NAME
  when 'work_bookings' then 'A work or babysitting booking was '
  when 'transactions' then 'A money transaction was '
  when 'schedules' then 'A work shift was '
  when 'recurring_shift_rules' then 'A recurring work pattern was '
  when 'calendar_events' then 'A calendar event was '
  when 'chores' then 'A household task was '
  when 'chore_completions' then 'A task completion was '
  when 'reminders' then 'A reminder was '
  when 'savings_transactions' then 'A savings entry was '
  when 'shopping_items' then 'A shopping item was '
  when 'date_plans' then 'A date plan was '
  when 'weekly_plans' then 'A weekly plan was '
  when 'household_documents' then 'A household document reminder was '
  when 'appreciation_notes' then 'A Little Things note was '
  when 'bills' then 'A bill was '
  when 'financial_accounts' then 'A money account was '
  when 'savings_goals' then 'A savings goal was '
  when 'budgets' then 'A household budget was '
  else 'A household item was ' end || verb || '.';
 insert into public.notifications(household_id,user_id,message,read,created_at)
 select h, hm.user_id, msg, false, now() from public.household_members hm where hm.household_id=h;
 if TG_OP='DELETE' then return OLD; else return NEW; end if;
end $$;
revoke all on function private.notify_household_change() from public, anon, authenticated;
drop trigger if exists notify_household_change on public.recurring_shift_rules;
create trigger notify_household_change after insert or update or delete on public.recurring_shift_rules for each row execute function private.notify_household_change();
drop trigger if exists notify_household_change on public.budgets;
create trigger notify_household_change after insert or update or delete on public.budgets for each row execute function private.notify_household_change();
