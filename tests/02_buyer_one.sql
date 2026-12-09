-- T2. Checkout and read own order. Run as neondb_owner or buyer_one.
BEGIN;
SET LOCAL ROLE buyer_one;
SELECT public.place_order(299,100,2);
SELECT current_database(), session_user, current_user AS acting_as,  1 AS expected, count(*) AS observed, count(*)=1 AS passed FROM public.order_total t JOIN public.public_catalog c ON c.listing_id=100 WHERE t.order_id=299 AND t.total_cents=2*c.price_cents;
ROLLBACK;
