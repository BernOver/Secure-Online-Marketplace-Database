-- T1. Edit own listing. Run as neondb_owner or seller_one.
BEGIN;
SET LOCAL ROLE seller_one;
WITH changed AS (UPDATE public.listing SET price_cents=1300 WHERE listing_id=100 RETURNING price_cents)
SELECT current_database(), session_user, current_user AS acting_as,  1 AS expected, count(*) AS observed, count(*)=1 AS passed FROM changed WHERE price_cents=1300;
ROLLBACK;
