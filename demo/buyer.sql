BEGIN;
SET LOCAL ROLE buyer_one;

-- Expect listings 100 and 102.
SELECT listing_id, title, price_cents FROM public.public_catalog ORDER BY listing_id;

-- Buy two sample notebooks. Expect a total of 2400 cents.
SELECT public.place_order(900, 100, 2);
SELECT order_id, total_cents FROM public.order_total WHERE order_id = 900;

ROLLBACK;
