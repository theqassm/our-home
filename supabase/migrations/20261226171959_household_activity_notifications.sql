-- Notify both household members when tasks are completed, reminders change, or savings entries are added.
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
 msg:=case TG_TABLE_NAME when 'chore_completions' then 'A task completion was ' when 'reminders' then 'A reminder was ' when 'savings_transactions' then 'A savings entry was ' else 'A household item was ' end || verb || '.';
 insert into public.notifications(household_id,user_id,message,read,created_at)
 select h, hm.user_id, msg, false, now() from public.household_members hm where hm.household_id=h;
 if TG_OP='DELETE' then return OLD; else return NEW; end if;
end $$;
revoke all on function private.notify_household_change() from public, anon, authenticated;
drop trigger if exists notify_household_change on public.chore_completions;
create trigger notify_household_change after insert or update or delete on public.chore_completions for each row execute function private.notify_household_change();
drop trigger if exists notify_household_change on public.reminders;
create trigger notify_household_change after insert or update or delete on public.reminders for each row execute function private.notify_household_change();
drop trigger if exists notify_household_change on public.savings_transactions;
create trigger notify_household_change after insert or update or delete on public.savings_transactions for each row execute function private.notify_household_change();
