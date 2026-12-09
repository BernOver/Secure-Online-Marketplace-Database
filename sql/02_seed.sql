BEGIN;
DO $$
BEGIN
    IF current_database() <> 'neondb' THEN
        RAISE EXCEPTION 'Select neondb before running this file';
    END IF;
END $$;
SET LOCAL search_path = pg_catalog, public, pg_temp;

-- Step 3. Insert the sample records. Each row follows the column list.
INSERT INTO public.marketplace_user (user_id, account_status) VALUES
    (1, 'active'),
    (2, 'active'),
    (3, 'active'),
    (4, 'active'),
    (5, 'active'),
    (6, 'active'),
    (7, 'active'),
    (8, 'active');

INSERT INTO public.public_profile (user_id, handle, display_name) VALUES
    (1, 'buyer-one', 'Buyer One'),
    (2, 'buyer-two', 'Buyer Two'),
    (3, 'seller-one', 'Seller One'),
    (4, 'seller-two', 'Seller Two');

INSERT INTO public.approved_category (category_id, category_name) VALUES
    (10, 'Books'),
    (11, 'Games');

INSERT INTO public.listing (listing_id, seller_id, category_id, title, price_cents, listing_status) VALUES
    (100, 3, 10, 'Sample notebook', 1200, 'published'),
    (101, 3, 10, 'Sample planner', 800, 'draft'),
    (102, 4, 11, 'Sample board game', 2500, 'published');

INSERT INTO public.marketplace_order (order_id, buyer_id, seller_id, order_status) VALUES
    (200, 1, 3, 'completed'),
    (201, 2, 4, 'placed');

INSERT INTO public.order_item (order_id, listing_id, seller_id, quantity, unit_price_cents) VALUES
    (200, 100, 3, 2, 1200),
    (201, 102, 4, 1, 2500);

INSERT INTO public.payment_reference (order_id, synthetic_reference) VALUES
    (200, 'SYNTH-ORDER-200'),
    (201, 'SYNTH-ORDER-201');

INSERT INTO public.marketplace_message (message_id, order_id, sender_side, message_body) VALUES
    (300, 200, 'buyer', 'Synthetic question about order 200.'),
    (301, 200, 'seller', 'Synthetic reply for order 200.'),
    (302, 201, 'buyer', 'Synthetic question about order 201.');

INSERT INTO public.order_review (order_id, buyer_id, qualifying_status, rating) VALUES
    (200, 1, 'completed', 5);
INSERT INTO public.support_agent (user_id) VALUES
    (5),
    (6);
INSERT INTO public.support_case (case_id, order_id, assigned_agent_id, case_status) VALUES
    (400, 200, 5, 'open'),
    (401, 201, 6, 'open');

WITH recorded AS (
    INSERT INTO public.admin_account_action (action_id, actor_id, target_id, action_type, occurred_at) VALUES
        (500, 8, 7, 'suspend', '2026-01-01 12:00:00') RETURNING target_id
)
UPDATE public.marketplace_user SET account_status='suspended'
WHERE user_id IN (SELECT target_id FROM recorded);
INSERT INTO public.security_audit_event (event_id, occurred_at, session_identity, effective_identity, event_type, object_ref, outcome, request_ref) VALUES
    (600, '2026-01-01 12:00:00', 'fixture_setup', 'fixture_setup',
     'account_suspended', 'account:7', 'allowed', 'demo-500');

COMMIT;
