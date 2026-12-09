-- T10. Unassigned case hidden. Run as neondb_owner or support_two.
BEGIN;
SET LOCAL ROLE support_two;
SELECT current_database(), session_user, current_user AS acting_as,  0 AS expected, count(*) AS observed, count(*)=0 AS passed FROM public.support_case WHERE case_id=400;
ROLLBACK;
