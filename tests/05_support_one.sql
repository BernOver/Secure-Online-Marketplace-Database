-- T5. Read assigned case. Run as neondb_owner or support_one.
BEGIN;
SET LOCAL ROLE support_one;
SELECT current_database(), session_user, current_user AS acting_as,  1 AS expected, count(*) AS observed, count(*)=1 AS passed FROM public.support_case WHERE case_id=400;
ROLLBACK;
