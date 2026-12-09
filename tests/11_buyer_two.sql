-- T11. Private conversation hidden. Run as neondb_owner or buyer_two.
BEGIN;
SET LOCAL ROLE buyer_two;
SELECT current_database(), session_user, current_user AS acting_as,  0 AS expected, count(*) AS observed, count(*)=0 AS passed FROM public.marketplace_message WHERE order_id=200;
ROLLBACK;
