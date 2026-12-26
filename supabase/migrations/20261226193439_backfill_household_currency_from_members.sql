UPDATE public.households h
SET currency = (
  SELECT p.currency
  FROM public.household_members hm
  JOIN public.profiles p ON p.id = hm.user_id
  WHERE hm.household_id = h.id
  GROUP BY p.currency
  ORDER BY count(*) DESC, p.currency
  LIMIT 1
)
WHERE h.created_by IS NULL
  AND h.currency = 'USD'
  AND EXISTS (
    SELECT 1 FROM public.household_members hm
    JOIN public.profiles p ON p.id = hm.user_id
    WHERE hm.household_id = h.id AND p.currency IS NOT NULL
  );

UPDATE public.bills b SET currency = h.currency FROM public.households h WHERE h.id=b.household_id AND b.owner_id IS NULL AND b.created_by IS NULL;
UPDATE public.debts d SET currency = h.currency FROM public.households h WHERE h.id=d.household_id AND d.owner_id IS NULL AND d.created_by IS NULL;
UPDATE public.savings_goals g SET currency = h.currency FROM public.households h WHERE h.id=g.household_id AND g.owner_id IS NULL AND g.created_by IS NULL;
UPDATE public.budgets b SET currency = h.currency FROM public.households h WHERE h.id=b.household_id AND b.owner_id IS NULL AND b.created_by IS NULL;
UPDATE public.savings_transactions st SET currency = sg.currency FROM public.savings_goals sg WHERE st.goal_id=sg.id AND st.currency IS DISTINCT FROM sg.currency;