UPDATE public.savings_transactions st
SET currency = sg.currency
FROM public.savings_goals sg
WHERE st.goal_id = sg.id
  AND st.currency IS DISTINCT FROM sg.currency;