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
