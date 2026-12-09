-- Source: 01_Create_Database.sql
BEGIN;
DO $$
BEGIN
    IF current_database() <> 'neondb' THEN
        RAISE EXCEPTION 'Select neondb before running this file';
    END IF;
END $$;
SET LOCAL search_path = pg_catalog, public, pg_temp;

-- Step 1. Create the group roles and login roles.
CREATE ROLE market_owner NOLOGIN;
CREATE ROLE market_migration NOLOGIN;
CREATE ROLE market_buyer NOLOGIN;
CREATE ROLE market_seller NOLOGIN;
CREATE ROLE market_support NOLOGIN;
CREATE ROLE market_auditor NOLOGIN;
CREATE ROLE market_admin NOLOGIN;
CREATE ROLE market_backup NOLOGIN;
CREATE ROLE market_emergency NOLOGIN;
CREATE ROLE market_checkout NOLOGIN;
CREATE ROLE buyer_one LOGIN;
CREATE ROLE buyer_two LOGIN;
CREATE ROLE seller_one LOGIN;
CREATE ROLE seller_two LOGIN;
CREATE ROLE support_one LOGIN;
CREATE ROLE support_two LOGIN;
CREATE ROLE admin_one LOGIN;
CREATE ROLE auditor_one LOGIN;


GRANT buyer_one, buyer_two, seller_one, seller_two,
      support_one, support_two, auditor_one, admin_one,
      market_buyer, market_seller, market_support, market_auditor, market_admin
TO neondb_owner WITH SET TRUE, INHERIT FALSE;

GRANT market_owner TO market_migration;
GRANT market_buyer TO buyer_one, buyer_two;
GRANT market_seller TO seller_one, seller_two;
GRANT market_support TO support_one, support_two;
GRANT market_admin TO admin_one;
GRANT market_auditor TO auditor_one;
GRANT market_checkout TO CURRENT_USER WITH SET TRUE, INHERIT FALSE;
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON DATABASE neondb FROM PUBLIC;
GRANT CONNECT ON DATABASE neondb
TO market_buyer, market_seller, market_support, market_auditor,
   market_admin, market_migration, market_backup;

-- Step 2. Create the parent tables before the tables that reference them.
CREATE TABLE public.marketplace_user (
    user_id         bigint PRIMARY KEY,
    account_status  varchar(12) NOT NULL,
    CHECK (account_status IN ('active', 'suspended'))
);

CREATE TABLE public.public_profile (
    user_id       bigint PRIMARY KEY,
    handle        varchar(60) NOT NULL UNIQUE,
    display_name  varchar(100) NOT NULL,
    CONSTRAINT public_profile_user_id_fkey
        FOREIGN KEY (user_id)
        REFERENCES public.marketplace_user (user_id)
);

CREATE TABLE public.approved_category (
    category_id    bigint PRIMARY KEY,
    category_name  varchar(80) NOT NULL UNIQUE
);

CREATE TABLE public.listing (
    listing_id      bigint PRIMARY KEY,
    seller_id       bigint NOT NULL,
    category_id     bigint NOT NULL,
    title           varchar(150) NOT NULL,
    price_cents     bigint NOT NULL,
    listing_status  varchar(12) NOT NULL,
    CHECK (price_cents BETWEEN 1 AND 100000000),
    CHECK (listing_status IN ('draft', 'published', 'retired')),
    CONSTRAINT listing_seller_id_fkey
        FOREIGN KEY (seller_id)
        REFERENCES public.marketplace_user (user_id),
    CONSTRAINT listing_category_id_fkey
        FOREIGN KEY (category_id)
        REFERENCES public.approved_category (category_id)
);

-- One seller per order. 
CREATE TABLE public.marketplace_order (
    order_id      bigint PRIMARY KEY,
    buyer_id      bigint NOT NULL,
    seller_id     bigint NOT NULL,
    order_status  varchar(12) NOT NULL,
    UNIQUE (order_id, seller_id),
    UNIQUE (order_id, buyer_id, order_status),
    CHECK (buyer_id <> seller_id),
    CHECK (order_status IN ('placed', 'completed', 'cancelled')),
    CONSTRAINT marketplace_order_buyer_id_fkey
        FOREIGN KEY (buyer_id)
        REFERENCES public.marketplace_user (user_id),
    CONSTRAINT marketplace_order_seller_id_fkey
        FOREIGN KEY (seller_id)
        REFERENCES public.marketplace_user (user_id)
);

-- Give the composite FK an exact unique parent key.
CREATE UNIQUE INDEX listing_seller_key ON public.listing (listing_id, seller_id);

CREATE TABLE public.order_item (
    order_id          bigint NOT NULL,
    listing_id        bigint NOT NULL,
    seller_id         bigint NOT NULL,
    quantity          int NOT NULL,
    unit_price_cents  bigint NOT NULL,
    PRIMARY KEY (order_id, listing_id),
    CHECK (quantity BETWEEN 1 AND 10000),
    CHECK (unit_price_cents BETWEEN 1 AND 100000000),
    FOREIGN KEY (order_id, seller_id)
        REFERENCES public.marketplace_order (order_id, seller_id),
    FOREIGN KEY (listing_id, seller_id)
        REFERENCES public.listing (listing_id, seller_id)
);

CREATE TABLE public.payment_reference (
    order_id             bigint PRIMARY KEY,
    synthetic_reference  varchar(60) NOT NULL UNIQUE,
    CHECK (synthetic_reference LIKE 'SYNTH-%'),
    CONSTRAINT payment_reference_order_id_fkey
        FOREIGN KEY (order_id)
        REFERENCES public.marketplace_order (order_id)
);


CREATE TABLE public.marketplace_message (
    message_id    bigint PRIMARY KEY,
    order_id      bigint NOT NULL,
    sender_side   varchar(6) NOT NULL,
    message_body  varchar(1000) NOT NULL,
    CHECK (sender_side IN ('buyer', 'seller')),
    CONSTRAINT marketplace_message_order_id_fkey
        FOREIGN KEY (order_id)
        REFERENCES public.marketplace_order (order_id)
);

CREATE TABLE public.order_review (
    order_id           bigint PRIMARY KEY,
    buyer_id           bigint NOT NULL,
    qualifying_status  varchar(12) NOT NULL,
    rating             int NOT NULL,
    CHECK (qualifying_status = 'completed'),
    CHECK (rating BETWEEN 1 AND 5),
    FOREIGN KEY (order_id, buyer_id, qualifying_status)
        REFERENCES public.marketplace_order (order_id, buyer_id, order_status)
);

CREATE TABLE public.support_agent (
    user_id  bigint PRIMARY KEY,
    CONSTRAINT support_agent_user_id_fkey
        FOREIGN KEY (user_id)
        REFERENCES public.marketplace_user (user_id)
);

CREATE TABLE public.support_case (
    case_id            bigint PRIMARY KEY,
    order_id           bigint NOT NULL,
    assigned_agent_id  bigint NOT NULL,
    case_status        varchar(12) NOT NULL,
    CHECK (case_status IN ('open', 'resolved')),
    CONSTRAINT support_case_order_id_fkey
        FOREIGN KEY (order_id)
        REFERENCES public.marketplace_order (order_id),
    CONSTRAINT support_case_assigned_agent_id_fkey
        FOREIGN KEY (assigned_agent_id)
        REFERENCES public.support_agent (user_id)
);

CREATE TABLE public.admin_account_action (
    action_id    bigint PRIMARY KEY,
    actor_id     bigint NOT NULL,
    target_id    bigint NOT NULL,
    action_type  varchar(12) NOT NULL,
    occurred_at  timestamp NOT NULL,
    CHECK (action_type IN ('suspend', 'reactivate')),
    CONSTRAINT admin_account_action_actor_id_fkey
        FOREIGN KEY (actor_id)
        REFERENCES public.marketplace_user (user_id),
    CONSTRAINT admin_account_action_target_id_fkey
        FOREIGN KEY (target_id)
        REFERENCES public.marketplace_user (user_id)
);

CREATE TABLE public.security_audit_event (
    event_id            bigint PRIMARY KEY,
    occurred_at         timestamp NOT NULL,
    session_identity    varchar(100) NOT NULL,
    effective_identity  varchar(100) NOT NULL,
    event_type          varchar(50) NOT NULL,
    object_ref          varchar(80) NOT NULL,
    outcome             varchar(12) NOT NULL,
    request_ref         varchar(60) NOT NULL,
    CHECK (outcome IN ('allowed', 'denied', 'error'))
);

CREATE INDEX order_by_buyer ON public.marketplace_order (buyer_id, order_id);
CREATE INDEX case_by_agent ON public.support_case (assigned_agent_id, case_id);
CREATE INDEX audit_by_time ON public.security_audit_event (occurred_at);

-- A projection of published listings and public profiles.
CREATE VIEW public.public_catalog WITH (security_barrier=true) AS
SELECT l.listing_id,
       l.title,
       l.price_cents,
       c.category_name,
       p.handle
FROM public.listing AS l
JOIN public.approved_category AS c ON c.category_id = l.category_id
JOIN public.public_profile AS p ON p.user_id = l.seller_id
WHERE l.listing_status = 'published';


CREATE VIEW public.order_total WITH (security_invoker=true) AS
SELECT order_id, SUM(quantity * unit_price_cents) AS total_cents
FROM public.order_item
GROUP BY order_id;

COMMIT;


-- Source: 02_Sythetic_data.sql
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


-- Source: 03_security.sql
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
