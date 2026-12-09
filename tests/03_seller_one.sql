-- T3. Read own fulfillment line. Run as neondb_owner or seller_one.
BEGIN;
SET LOCAL ROLE seller_one;
SELECT current_database(), session_user, current_user AS acting_as,  1 AS expected, count(*) AS observed, count(*)=1 AS passed FROM public.order_item WHERE order_id=200 AND listing_id=100 AND quantity=2;
ROLLBACK;
