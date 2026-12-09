-- T7. Other seller update denied. Run as neondb_owner or seller_two.
BEGIN;
SET LOCAL ROLE seller_two;
WITH changed AS (UPDATE public.listing SET price_cents=999 WHERE listing_id=100 RETURNING listing_id)
SELECT current_database(), session_user, current_user AS acting_as,  0 AS expected, count(*) AS observed, count(*)=0 AS passed FROM changed;
ROLLBACK;
