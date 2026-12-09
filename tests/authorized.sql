BEGIN;
SET LOCAL ROLE buyer_one;
DO $$
BEGIN
    IF (SELECT array_agg(listing_id ORDER BY listing_id) FROM public.public_catalog)
        IS DISTINCT FROM ARRAY[100, 102]::bigint[] THEN
        RAISE EXCEPTION 'Expected two published listings';
    END IF;
    PERFORM public.place_order(900, 100, 2);
    IF (SELECT total_cents FROM public.order_total WHERE order_id = 900)
        IS DISTINCT FROM 2400::numeric OR
        (SELECT synthetic_reference FROM public.payment_reference WHERE order_id = 900)
        IS DISTINCT FROM 'SYNTH-900' THEN
        RAISE EXCEPTION 'Expected an order total and a synthetic payment reference';
    END IF;
END $$;
SET LOCAL ROLE seller_two;
DO $$
BEGIN
    UPDATE public.marketplace_order SET order_status = 'completed' WHERE order_id = 201;
    IF NOT FOUND THEN RAISE EXCEPTION 'Expected seller to complete order 201'; END IF;
END $$;
SET LOCAL ROLE support_one;
DO $$
BEGIN
    UPDATE public.support_case SET case_status = 'resolved' WHERE case_id = 400;
    IF NOT FOUND THEN RAISE EXCEPTION 'Expected agent to resolve case 400'; END IF;
END $$;
SET LOCAL ROLE admin_one;
SELECT public.change_account(901, 7, 'active');
SET LOCAL ROLE auditor_one;
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM public.security_audit_event
                   WHERE event_id = 901 AND outcome = 'allowed') THEN
        RAISE EXCEPTION 'Expected an audit event for the account change';
    END IF;
END $$;
ROLLBACK;
SELECT 'PASS authorized' AS result;
