DROP POLICY IF EXISTS household_members_all ON public.appreciation_notes;
DROP POLICY IF EXISTS appreciation_notes_select_visible ON public.appreciation_notes;
CREATE POLICY appreciation_notes_select_visible ON public.appreciation_notes FOR SELECT TO authenticated
USING (private.is_member(household_id) AND (author_id=(select auth.uid()) OR recipient_id IS NULL OR recipient_id=(select auth.uid())));
DROP POLICY IF EXISTS appreciation_notes_insert_author ON public.appreciation_notes;
CREATE POLICY appreciation_notes_insert_author ON public.appreciation_notes FOR INSERT TO authenticated
WITH CHECK (private.is_member(household_id) AND author_id=(select auth.uid()) AND (recipient_id IS NULL OR EXISTS (
 SELECT 1 FROM public.household_members hm WHERE hm.household_id=appreciation_notes.household_id AND hm.user_id=appreciation_notes.recipient_id
)));
DROP POLICY IF EXISTS appreciation_notes_update_author ON public.appreciation_notes;
CREATE POLICY appreciation_notes_update_author ON public.appreciation_notes FOR UPDATE TO authenticated
USING (private.is_member(household_id) AND author_id=(select auth.uid()))
WITH CHECK (private.is_member(household_id) AND author_id=(select auth.uid()) AND (recipient_id IS NULL OR EXISTS (
 SELECT 1 FROM public.household_members hm WHERE hm.household_id=appreciation_notes.household_id AND hm.user_id=appreciation_notes.recipient_id
)));
DROP POLICY IF EXISTS appreciation_notes_delete_author ON public.appreciation_notes;
CREATE POLICY appreciation_notes_delete_author ON public.appreciation_notes FOR DELETE TO authenticated
USING (private.is_member(household_id) AND author_id=(select auth.uid()));
DROP POLICY IF EXISTS appreciation_note_reads_select_own ON public.appreciation_note_reads;
CREATE POLICY appreciation_note_reads_select_own ON public.appreciation_note_reads FOR SELECT TO authenticated
USING (user_id=(select auth.uid()));
DROP POLICY IF EXISTS appreciation_note_reads_insert_recipient ON public.appreciation_note_reads;
CREATE POLICY appreciation_note_reads_insert_recipient ON public.appreciation_note_reads FOR INSERT TO authenticated
WITH CHECK (user_id=(select auth.uid()) AND EXISTS (
 SELECT 1 FROM public.appreciation_notes n WHERE n.id=note_id AND private.is_member(n.household_id)
 AND (n.recipient_id IS NULL OR n.recipient_id=(select auth.uid()))
));
DROP POLICY IF EXISTS appreciation_note_reads_update_recipient ON public.appreciation_note_reads;
CREATE POLICY appreciation_note_reads_update_recipient ON public.appreciation_note_reads FOR UPDATE TO authenticated
USING (user_id=(select auth.uid()) AND EXISTS (
 SELECT 1 FROM public.appreciation_notes n WHERE n.id=note_id AND private.is_member(n.household_id)
 AND (n.recipient_id IS NULL OR n.recipient_id=(select auth.uid()))
))
WITH CHECK (user_id=(select auth.uid()) AND EXISTS (
 SELECT 1 FROM public.appreciation_notes n WHERE n.id=note_id AND private.is_member(n.household_id)
 AND (n.recipient_id IS NULL OR n.recipient_id=(select auth.uid()))
));
DROP POLICY IF EXISTS appreciation_note_reads_delete_own ON public.appreciation_note_reads;
CREATE POLICY appreciation_note_reads_delete_own ON public.appreciation_note_reads FOR DELETE TO authenticated
USING (user_id=(select auth.uid()));

CREATE OR REPLACE FUNCTION private.notify_household_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'public', 'private'
AS $function$
declare h uuid; actor uuid; verb text; msg text; note_recipient uuid;
begin
 if TG_OP='DELETE' then h:=OLD.household_id; else h:=NEW.household_id; end if;
 actor:=auth.uid();
 if TG_TABLE_NAME='household_members' then
  if actor is null then if TG_OP='DELETE' then actor:=OLD.user_id; else actor:=NEW.user_id; end if; end if;
  if h is null then if TG_OP='DELETE' then return OLD; else return NEW; end if; end if;
 else
  if h is null or actor is null or not private.is_member(h) then if TG_OP='DELETE' then return OLD; else return NEW; end if; end if;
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
  when 'debts' then 'A debt record was '
  when 'child_profiles' then 'A child profile was '
  when 'child_expenses' then 'A child expense was '
  when 'household_members' then 'A household member was '
  else 'A household item was '
 end || verb || '.';
 if TG_TABLE_NAME='appreciation_notes' then
  if TG_OP='DELETE' then note_recipient:=OLD.recipient_id; else note_recipient:=NEW.recipient_id; end if;
  if note_recipient is not null then
   insert into public.notifications(household_id,user_id,message,read,created_at)
   select h,note_recipient,msg,false,now()
   where note_recipient<>actor and exists(select 1 from public.household_members hm where hm.household_id=h and hm.user_id=note_recipient);
  else
   insert into public.notifications(household_id,user_id,message,read,created_at)
   select h,hm.user_id,msg,false,now() from public.household_members hm where hm.household_id=h and hm.user_id<>actor;
  end if;
 else
  insert into public.notifications(household_id,user_id,message,read,created_at)
  select h,hm.user_id,msg,false,now() from public.household_members hm where hm.household_id=h and hm.user_id<>actor;
 end if;
 if TG_OP='DELETE' then return OLD; else return NEW; end if;
end
$function$;
