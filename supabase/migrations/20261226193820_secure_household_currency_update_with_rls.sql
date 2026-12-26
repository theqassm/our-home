DROP FUNCTION IF EXISTS public.set_household_currency(uuid,text);
GRANT UPDATE (currency) ON TABLE public.households TO authenticated;
DROP POLICY IF EXISTS households_update_currency_member ON public.households;
CREATE POLICY households_update_currency_member
ON public.households
FOR UPDATE
TO authenticated
USING (private.is_member(id))
WITH CHECK (private.is_member(id));
