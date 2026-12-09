BEGIN;
DO $$
BEGIN
    IF current_database() <> 'neondb' THEN
        RAISE EXCEPTION 'Select neondb before running this file';
    END IF;
END $$;
SET LOCAL search_path = pg_catalog, public, pg_temp;

-- Link each login to its marketplace account.
CREATE TABLE public.login_map (
    login_name name PRIMARY KEY,
    user_id    bigint NOT NULL UNIQUE REFERENCES public.marketplace_user (user_id)
);
INSERT INTO public.login_map (login_name, user_id) VALUES
    ('buyer_one', 1),
    ('buyer_two', 2),
    ('seller_one', 3),
    ('seller_two', 4),
    ('support_one', 5),
    ('support_two', 6),
    ('admin_one', 8);
CREATE FUNCTION public.actor_id()
RETURNS bigint
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
    SELECT m.user_id
    FROM public.login_map AS m
    JOIN public.marketplace_user AS u USING (user_id)
    WHERE m.login_name = CASE
        WHEN session_user = 'neondb_owner'
            THEN current_setting('role')::name
        ELSE session_user
    END
      AND u.account_status = 'active';
$$;
-- Step 5. Grant each role the operations it needs.
REVOKE ALL ON FUNCTION public.actor_id() FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO market_buyer, market_seller, market_support, market_admin, market_auditor, market_checkout, market_backup;

GRANT EXECUTE ON FUNCTION public.actor_id() TO market_buyer, market_seller, market_support, market_admin, market_checkout;
GRANT SELECT ON public.public_catalog, public.public_profile TO market_buyer, market_seller;
GRANT SELECT ON public.approved_category TO market_seller;
GRANT SELECT, INSERT ON public.listing TO market_seller;
GRANT UPDATE(title, price_cents, category_id, listing_status) ON public.listing TO market_seller;
GRANT SELECT ON public.marketplace_order, public.order_item, public.order_total, public.marketplace_message, public.order_review TO market_buyer;
GRANT SELECT(order_id, seller_id, order_status) ON public.marketplace_order TO market_seller;
GRANT SELECT(order_id, listing_id, quantity, seller_id) ON public.order_item TO market_seller;
GRANT UPDATE(order_status) ON public.marketplace_order TO market_seller;
GRANT SELECT ON public.marketplace_message TO market_seller;
GRANT INSERT ON public.marketplace_message TO market_seller, market_buyer;
GRANT INSERT ON public.order_review TO market_buyer;
GRANT SELECT, UPDATE(case_status) ON public.support_case TO market_support;
GRANT SELECT(event_id, occurred_at, event_type, object_ref, outcome, request_ref) ON public.security_audit_event TO market_auditor;
GRANT SELECT ON public.payment_reference TO market_buyer;
GRANT SELECT ON public.marketplace_user, public.public_profile, public.approved_category, public.listing, public.marketplace_order, public.order_item, public.payment_reference, public.marketplace_message, public.order_review, public.support_agent, public.support_case, public.admin_account_action, public.security_audit_event, public.login_map, public.public_catalog, public.order_total TO market_backup;
-- Step 6. Enable row security and define access to existing and new rows.
ALTER TABLE public.listing ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.listing FORCE ROW LEVEL SECURITY;
CREATE POLICY backup_read ON public.listing
FOR SELECT TO market_backup
USING (true);
ALTER TABLE public.marketplace_order ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.marketplace_order FORCE ROW LEVEL SECURITY;
CREATE POLICY backup_read ON public.marketplace_order
FOR SELECT TO market_backup
USING (true);
ALTER TABLE public.order_item ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_item FORCE ROW LEVEL SECURITY;
CREATE POLICY backup_read ON public.order_item
FOR SELECT TO market_backup
USING (true);
ALTER TABLE public.marketplace_message ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.marketplace_message FORCE ROW LEVEL SECURITY;
CREATE POLICY backup_read ON public.marketplace_message
FOR SELECT TO market_backup
USING (true);
ALTER TABLE public.order_review ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_review FORCE ROW LEVEL SECURITY;
CREATE POLICY backup_read ON public.order_review
FOR SELECT TO market_backup
USING (true);
ALTER TABLE public.support_case ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.support_case FORCE ROW LEVEL SECURITY;
CREATE POLICY backup_read ON public.support_case
FOR SELECT TO market_backup
USING (true);
ALTER TABLE public.payment_reference ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payment_reference FORCE ROW LEVEL SECURITY;
CREATE POLICY backup_read ON public.payment_reference
FOR SELECT TO market_backup
USING (true);
CREATE POLICY catalog_read ON public.listing
FOR SELECT TO CURRENT_USER
USING (listing_status='published');
CREATE POLICY own_listing ON public.listing
TO market_seller
USING (seller_id=public.actor_id())
WITH CHECK (seller_id=public.actor_id());
CREATE POLICY buyer_order ON public.marketplace_order
FOR SELECT TO market_buyer
USING (buyer_id=public.actor_id());
CREATE POLICY seller_order ON public.marketplace_order
FOR SELECT TO market_seller
USING (seller_id=public.actor_id());
CREATE POLICY fulfill ON public.marketplace_order
FOR UPDATE TO market_seller
USING (seller_id=public.actor_id() AND order_status='placed')
WITH CHECK (seller_id=public.actor_id() AND order_status='completed');
CREATE POLICY seller_items ON public.order_item
FOR SELECT TO market_seller
USING (seller_id=public.actor_id());
CREATE POLICY buyer_items ON public.order_item
FOR SELECT TO market_buyer
USING (EXISTS (
    SELECT 1
    FROM public.marketplace_order AS o
    WHERE o.order_id=order_item.order_id
));
CREATE POLICY own_payment ON public.payment_reference
FOR SELECT TO market_buyer
USING (EXISTS (
    SELECT 1
    FROM public.marketplace_order AS o
    WHERE o.order_id=payment_reference.order_id
));
CREATE POLICY conversation ON public.marketplace_message
FOR SELECT TO market_buyer, market_seller
USING (EXISTS (
    SELECT 1
    FROM public.marketplace_order AS o
    WHERE o.order_id=marketplace_message.order_id
));
CREATE POLICY buyer_message ON public.marketplace_message
FOR INSERT TO market_buyer
WITH CHECK (sender_side='buyer' AND EXISTS (SELECT 1 FROM public.marketplace_order o WHERE o.order_id=marketplace_message.order_id AND o.buyer_id=public.actor_id()));
CREATE POLICY seller_message ON public.marketplace_message
FOR INSERT TO market_seller
WITH CHECK (sender_side='seller' AND EXISTS (SELECT 1 FROM public.marketplace_order o WHERE o.order_id=marketplace_message.order_id AND o.seller_id=public.actor_id()));
CREATE POLICY review_own ON public.order_review
TO market_buyer
USING (buyer_id=public.actor_id())
WITH CHECK (buyer_id=public.actor_id());
CREATE POLICY assigned_case ON public.support_case
TO market_support
USING (assigned_agent_id=public.actor_id())
WITH CHECK (assigned_agent_id=public.actor_id());
GRANT SELECT ON public.listing TO market_checkout;
GRANT INSERT ON public.marketplace_order, public.order_item, public.payment_reference TO market_checkout;
CREATE POLICY available ON public.listing
FOR SELECT TO market_checkout
USING (listing_status='published');
CREATE POLICY new_order ON public.marketplace_order
FOR INSERT TO market_checkout
WITH CHECK (buyer_id=public.actor_id());
CREATE POLICY new_item ON public.order_item
FOR INSERT TO market_checkout
WITH CHECK (true);
CREATE POLICY new_payment ON public.payment_reference
FOR INSERT TO market_checkout
WITH CHECK (true);
RESET ROLE;
GRANT CREATE ON SCHEMA public TO market_checkout;
SET LOCAL ROLE market_checkout;
-- Step 7. Use one transaction for an order, its item and its payment reference.
CREATE FUNCTION public.place_order(p_order bigint, p_listing bigint, p_quantity integer)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    item public.listing%ROWTYPE;
BEGIN
    SELECT * INTO STRICT item FROM public.listing WHERE listing_id=p_listing;
    INSERT INTO public.marketplace_order (order_id, buyer_id, seller_id, order_status) VALUES (p_order, public.actor_id(), item.seller_id, 'placed');
    INSERT INTO public.order_item (order_id, listing_id, seller_id, quantity, unit_price_cents) VALUES (p_order, p_listing, item.seller_id, p_quantity, item.price_cents);
    INSERT INTO public.payment_reference (order_id, synthetic_reference) VALUES (p_order, 'SYNTH-' || p_order);
END;
$$;
REVOKE ALL ON FUNCTION public.place_order(bigint, bigint, integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.place_order(bigint, bigint, integer) TO market_buyer;
RESET ROLE;
REVOKE CREATE ON SCHEMA public FROM market_checkout;

-- Step 8. Record the account change and its audit event together.
CREATE FUNCTION public.change_account(p_action bigint, p_target bigint, p_status text) RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    admin_id bigint := public.actor_id();
BEGIN
    IF admin_id IS NULL OR p_status IS NULL OR p_status NOT IN ('active', 'suspended') THEN RAISE EXCEPTION 'Invalid account action'; END IF;
    UPDATE public.marketplace_user SET account_status=p_status WHERE user_id=p_target;
    IF NOT FOUND THEN RAISE EXCEPTION 'Account does not exist'; END IF;
    INSERT INTO public.admin_account_action (action_id, actor_id, target_id, action_type, occurred_at) VALUES (p_action, admin_id, p_target,
    CASE WHEN p_status='active' THEN 'reactivate' ELSE 'suspend' END, current_timestamp);
    INSERT INTO public.security_audit_event (event_id, occurred_at, session_identity, effective_identity, event_type, object_ref, outcome, request_ref) VALUES (p_action, current_timestamp, session_user, current_user,
    'account_' || p_status, 'account:' || p_target, 'allowed', 'admin-' || p_action);
END;
$$;
REVOKE ALL ON FUNCTION public.change_account(bigint, bigint, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.change_account(bigint, bigint, text) TO market_admin;

COMMIT;
