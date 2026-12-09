BEGIN;
SET LOCAL ROLE buyer_one;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM public.marketplace_order WHERE order_id = 201)
       OR EXISTS (SELECT 1 FROM public.payment_reference WHERE order_id = 201) THEN
        RAISE EXCEPTION 'Another buyer''s order or payment reference was visible';
    END IF;
    BEGIN
        PERFORM public.change_account(902, 7, 'active');
        RAISE EXCEPTION 'Buyer could call an admin function';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
    BEGIN
        INSERT INTO public.marketplace_message VALUES (903, 201, 'buyer', 'Synthetic test');
        RAISE EXCEPTION 'Buyer could post to another order';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
    BEGIN
        PERFORM public.place_order(904, 100, 0);
        RAISE EXCEPTION 'Checkout accepted zero items';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
    IF EXISTS (SELECT 1 FROM public.marketplace_order WHERE order_id = 904) THEN
        RAISE EXCEPTION 'Failed checkout left an order behind';
    END IF;
END $$;
SET LOCAL ROLE support_one;
DO $$
BEGIN
    UPDATE public.support_case SET case_status = 'resolved' WHERE case_id = 401;
    IF FOUND THEN RAISE EXCEPTION 'Agent could update an unassigned case'; END IF;
END $$;
ROLLBACK;
SELECT 'PASS denied' AS result;
