-- T9. Policy modification denied. Run as neondb_owner or buyer_one.
BEGIN;
SET LOCAL ROLE buyer_one;
DO $$ BEGIN
    BEGIN
        ALTER POLICY buyer_order ON public.marketplace_order USING (false);
        RAISE EXCEPTION 'Expected permission denial';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
END $$;
SELECT current_database(), session_user, current_user AS acting_as,  '42501' AS observed_sqlstate, true AS passed;
ROLLBACK;
