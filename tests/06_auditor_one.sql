-- T6. Read approved audit evidence. Run as neondb_owner or auditor_one.
BEGIN;
SET LOCAL ROLE auditor_one;
SELECT current_database(), session_user, current_user AS acting_as,  1 AS expected, count(event_id) AS observed, count(event_id)=1 AS passed FROM public.security_audit_event WHERE event_id=600;
ROLLBACK;
