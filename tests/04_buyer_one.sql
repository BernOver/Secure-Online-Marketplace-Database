-- T4. Read participant conversation. Run as neondb_owner or buyer_one.
BEGIN;
SET LOCAL ROLE buyer_one;
SELECT current_database(), session_user, current_user AS acting_as,  2 AS expected, count(*) AS observed, count(*)=2 AS passed FROM public.marketplace_message WHERE order_id=200;
ROLLBACK;
