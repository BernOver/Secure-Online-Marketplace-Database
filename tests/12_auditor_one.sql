-- T12. Audit deletion denied. Run as neondb_owner or auditor_one.
BEGIN;
SET LOCAL ROLE auditor_one;
DO $$ BEGIN
    BEGIN
        DELETE FROM public.security_audit_event WHERE event_id=600;
        RAISE EXCEPTION 'Expected permission denial';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
END $$;
SELECT current_database(), session_user, current_user AS acting_as,  '42501' AS observed_sqlstate, true AS passed;
ROLLBACK;
