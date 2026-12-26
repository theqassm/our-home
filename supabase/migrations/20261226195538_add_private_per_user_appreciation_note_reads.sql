CREATE TABLE IF NOT EXISTS public.appreciation_note_reads (
 note_id uuid NOT NULL REFERENCES public.appreciation_notes(id) ON DELETE CASCADE,
 user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
 read_at timestamptz NOT NULL DEFAULT now(),
 PRIMARY KEY (note_id,user_id)
);
CREATE INDEX IF NOT EXISTS appreciation_note_reads_user_idx ON public.appreciation_note_reads(user_id);
ALTER TABLE public.appreciation_note_reads ENABLE ROW LEVEL SECURITY;
GRANT SELECT,INSERT,UPDATE,DELETE ON public.appreciation_note_reads TO authenticated;
DROP POLICY IF EXISTS appreciation_note_reads_select_own ON public.appreciation_note_reads;
CREATE POLICY appreciation_note_reads_select_own ON public.appreciation_note_reads FOR SELECT TO authenticated
USING (user_id=(select auth.uid()));
DROP POLICY IF EXISTS appreciation_note_reads_insert_recipient ON public.appreciation_note_reads;
CREATE POLICY appreciation_note_reads_insert_recipient ON public.appreciation_note_reads FOR INSERT TO authenticated
WITH CHECK (user_id=(select auth.uid()) AND EXISTS (
 SELECT 1 FROM public.appreciation_notes n WHERE n.id=note_id
 AND private.is_member(n.household_id)
 AND (n.recipient_id IS NULL OR n.recipient_id=(select auth.uid()))
));
DROP POLICY IF EXISTS appreciation_note_reads_update_recipient ON public.appreciation_note_reads;
CREATE POLICY appreciation_note_reads_update_recipient ON public.appreciation_note_reads FOR UPDATE TO authenticated
USING (user_id=(select auth.uid()) AND EXISTS (
 SELECT 1 FROM public.appreciation_notes n WHERE n.id=note_id
 AND private.is_member(n.household_id)
 AND (n.recipient_id IS NULL OR n.recipient_id=(select auth.uid()))
))
WITH CHECK (user_id=(select auth.uid()) AND EXISTS (
 SELECT 1 FROM public.appreciation_notes n WHERE n.id=note_id
 AND private.is_member(n.household_id)
 AND (n.recipient_id IS NULL OR n.recipient_id=(select auth.uid()))
));
DROP POLICY IF EXISTS appreciation_note_reads_delete_own ON public.appreciation_note_reads;
CREATE POLICY appreciation_note_reads_delete_own ON public.appreciation_note_reads FOR DELETE TO authenticated
USING (user_id=(select auth.uid()));
