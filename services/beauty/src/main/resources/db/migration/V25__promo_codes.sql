-- Salon-funded promo codes (ADR-025). Beauty's own tables with the semantics of the Home Services promo engine: nothing
-- is shared with or read from another service. All discount maths happens on the server (PromoCalculator).
SET LOCAL lock_timeout = '10s';

-- A code belongs to one salon and is unique within it, so it stays unique whatever shard the salon's city is on.
CREATE TABLE beauty_promo_code (
    id                 uuid PRIMARY KEY,
    partner_id         uuid        NOT NULL REFERENCES partner (id) ON DELETE CASCADE,
    code               text        NOT NULL CHECK (code ~ '^[A-Z0-9][A-Z0-9_-]{2,31}$'),
    kind               text        NOT NULL CHECK (kind IN ('fixed', 'percent')),
    value              bigint      NOT NULL CHECK (value > 0),
    audience_rule      text        NOT NULL DEFAULT 'any' CHECK (audience_rule IN ('any', 'first_order', 'repeat_order')),
    min_order_tenge    bigint      NOT NULL DEFAULT 0 CHECK (min_order_tenge >= 0),
    max_discount_tenge bigint      CHECK (max_discount_tenge IS NULL OR max_discount_tenge > 0),
    starts_at          timestamptz NOT NULL,
    ends_at            timestamptz NOT NULL,
    total_limit        integer     CHECK (total_limit IS NULL OR total_limit > 0),
    per_user_limit     integer     NOT NULL DEFAULT 1 CHECK (per_user_limit > 0),
    budget_tenge       bigint      CHECK (budget_tenge IS NULL OR budget_tenge > 0),
    reserved_tenge     bigint      NOT NULL DEFAULT 0 CHECK (reserved_tenge >= 0),
    spent_tenge        bigint      NOT NULL DEFAULT 0 CHECK (spent_tenge >= 0),
    funding            text        NOT NULL DEFAULT 'business' CHECK (funding IN ('business', 'zangar', 'shared')),
    platform_share_bps integer     NOT NULL DEFAULT 0 CHECK (platform_share_bps BETWEEN 0 AND 10000),
    active             boolean     NOT NULL DEFAULT true,
    created_by         text        NOT NULL CHECK (length(created_by) BETWEEN 1 AND 128),
    created_at         timestamptz NOT NULL DEFAULT current_timestamp,
    deactivated_at     timestamptz,
    city_id            uuid,
    CONSTRAINT beauty_promo_period CHECK (ends_at > starts_at),
    CONSTRAINT beauty_promo_percent_range CHECK (kind <> 'percent' OR value BETWEEN 1 AND 100),
    CONSTRAINT beauty_promo_budget_within CHECK (budget_tenge IS NULL OR reserved_tenge + spent_tenge <= budget_tenge),
    CONSTRAINT beauty_promo_funding_share CHECK (
        (funding = 'zangar' AND platform_share_bps = 10000) OR
        (funding = 'business' AND platform_share_bps = 0) OR
        (funding = 'shared' AND platform_share_bps BETWEEN 1 AND 9999)),
    -- Owner decision 2026-12-30: ZANGAR money is off. A later migration drops this when it is approved.
    CONSTRAINT beauty_promo_zangar_funding_disabled CHECK (funding = 'business')
);
CREATE UNIQUE INDEX beauty_promo_code_uq ON beauty_promo_code (partner_id, code);

-- One row per appointment that uses a code: reserved -> redeemed | released, redeemed -> reversed.
CREATE TABLE beauty_promo_redemption (
    id                    uuid PRIMARY KEY,
    promo_id              uuid        NOT NULL REFERENCES beauty_promo_code (id) ON DELETE CASCADE,
    appointment_id        uuid        NOT NULL REFERENCES appointment_request (id) ON DELETE CASCADE,
    consumer_subject      text        NOT NULL CHECK (length(consumer_subject) BETWEEN 1 AND 128),
    status                text        NOT NULL CHECK (status IN ('reserved', 'redeemed', 'released', 'reversed')),
    order_amount_tenge    bigint      NOT NULL CHECK (order_amount_tenge > 0),
    discount_tenge        bigint      NOT NULL CHECK (discount_tenge > 0),
    platform_funded_tenge bigint      NOT NULL CHECK (platform_funded_tenge >= 0),
    business_funded_tenge bigint      NOT NULL CHECK (business_funded_tenge >= 0),
    created_at            timestamptz NOT NULL DEFAULT current_timestamp,
    updated_at            timestamptz NOT NULL DEFAULT current_timestamp,
    city_id               uuid,
    CONSTRAINT beauty_redemption_split CHECK (platform_funded_tenge + business_funded_tenge = discount_tenge),
    CONSTRAINT beauty_redemption_within_order CHECK (discount_tenge < order_amount_tenge)
);
CREATE UNIQUE INDEX beauty_redemption_live_uq ON beauty_promo_redemption (appointment_id)
    WHERE status IN ('reserved', 'redeemed');
CREATE INDEX idx_beauty_redemption_user ON beauty_promo_redemption (promo_id, consumer_subject)
    WHERE status IN ('reserved', 'redeemed');

-- Append-only money register: corrections are new rows. The runtime role may only insert and read.
CREATE TABLE beauty_promo_ledger (
    id            bigserial PRIMARY KEY,
    redemption_id uuid        NOT NULL REFERENCES beauty_promo_redemption (id) ON DELETE CASCADE,
    kind          text        NOT NULL CHECK (kind IN ('reserve', 'redeem', 'release', 'reverse')),
    funding       text        NOT NULL CHECK (funding IN ('platform', 'business')),
    amount_tenge  bigint      NOT NULL CHECK (amount_tenge > 0),
    created_at    timestamptz NOT NULL DEFAULT current_timestamp,
    city_id       uuid
);
CREATE INDEX idx_beauty_promo_ledger_redemption ON beauty_promo_ledger (redemption_id, id);

CREATE FUNCTION forbid_promo_ledger_change() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'beauty_promo_ledger is append-only';
END;
$$;
CREATE TRIGGER beauty_promo_ledger_guard BEFORE UPDATE ON beauty_promo_ledger
    FOR EACH ROW EXECUTE FUNCTION forbid_promo_ledger_change();

-- Refused codes per account, for the guessing limit. Holds no code.
CREATE TABLE beauty_promo_failure (
    id         bigserial PRIMARY KEY,
    subject    text        NOT NULL CHECK (length(subject) BETWEEN 1 AND 128),
    reason     text        NOT NULL CHECK (length(reason) BETWEEN 1 AND 40),
    created_at timestamptz NOT NULL
);
CREATE INDEX idx_beauty_promo_failure ON beauty_promo_failure (subject, created_at);

-- A code applied or removed before the money moved changes what is due; a claimed or confirmed amount never changes.
CREATE OR REPLACE FUNCTION guard_appointment_payment() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF OLD.status = 'succeeded' OR NEW.appointment_id <> OLD.appointment_id
            OR (NEW.amount_tenge <> OLD.amount_tenge AND OLD.status NOT IN ('created', 'disputed')) THEN
        RAISE EXCEPTION 'appointment payment terms are final';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER city_key_fill BEFORE INSERT OR UPDATE OF partner_id ON beauty_promo_code
    FOR EACH ROW EXECUTE FUNCTION city_key_fill('partner_id', 'partner', 'p.city_id');
CREATE TRIGGER city_key_fill BEFORE INSERT OR UPDATE OF appointment_id ON beauty_promo_redemption
    FOR EACH ROW EXECUTE FUNCTION city_key_fill('appointment_id', 'appointment_request', 'p.city_id');
CREATE TRIGGER city_key_fill BEFORE INSERT OR UPDATE OF redemption_id ON beauty_promo_ledger
    FOR EACH ROW EXECUTE FUNCTION city_key_fill('redemption_id', 'beauty_promo_redemption', 'p.city_id');

ALTER FUNCTION city_key_sources() RENAME TO city_key_sources_before_v25;
CREATE FUNCTION city_key_sources()
RETURNS TABLE (ord integer, child text, ref_column text, parent text, city_expr text)
LANGUAGE sql STABLE SET search_path = public, pg_temp AS $$
    SELECT * FROM city_key_sources_before_v25()
    UNION ALL
    VALUES (2501, 'beauty_promo_code', 'partner_id', 'partner', 'p.city_id'),
           (2502, 'beauty_promo_redemption', 'appointment_id', 'appointment_request', 'p.city_id'),
           (2503, 'beauty_promo_ledger', 'redemption_id', 'beauty_promo_redemption', 'p.city_id')
$$;

CREATE OR REPLACE FUNCTION city_move_catalog()
RETURNS TABLE (table_name text, placement text, via_column text, via_table text, key_columns text)
LANGUAGE sql IMMUTABLE AS $$
    VALUES
        ('service_category', 'reference', NULL::text, NULL::text, NULL::text),
        ('partner', 'city', NULL, NULL, NULL),
        ('service_offer', 'city', NULL, NULL, NULL),
        ('appointment_request', 'city', NULL, NULL, NULL),
        ('partner_member', 'city', NULL, NULL, NULL),
        ('partner_schedule', 'city', NULL, NULL, NULL),
        ('specialist', 'city', NULL, NULL, NULL),
        ('specialist_account_event', 'city', NULL, NULL, NULL),
        ('specialist_invite', 'city', NULL, NULL, NULL),
        ('specialist_time_off', 'city', NULL, NULL, NULL),
        ('specialist_schedule', 'city', NULL, NULL, NULL),
        ('specialist_break', 'city', NULL, NULL, NULL),
        ('consumer_favorite_salon', 'city', NULL, NULL, NULL),
        ('pro_role_grant', 'city', NULL, NULL, NULL),
        ('service_offer_image', 'city', NULL, NULL, NULL),
        ('appointment_event', 'city', NULL, NULL, NULL),
        ('appointment_item', 'city', NULL, NULL, NULL),
        ('appointment_payment', 'city', NULL, NULL, NULL),
        ('appointment_payment_event', 'city', NULL, NULL, NULL),
        ('completion_confirmation', 'city', NULL, NULL, NULL),
        ('notification_outbox', 'city', NULL, NULL, NULL),
        ('review', 'city', NULL, NULL, NULL),
        ('event_inbox', 'city', NULL, NULL, NULL),
        ('beauty_promo_code', 'city', NULL, NULL, NULL),
        ('beauty_promo_redemption', 'city', NULL, NULL, NULL),
        ('beauty_promo_ledger', 'city', NULL, NULL, NULL),
        ('beauty_promo_failure', 'global', NULL, NULL, NULL),
        ('control_audit_log', 'global', NULL, NULL, NULL),
        ('control_operator', 'global', NULL, NULL, NULL),
        ('notification_device', 'global', NULL, NULL, NULL),
        ('notification_preference', 'global', NULL, NULL, NULL),
        ('service_metadata', 'global', NULL, NULL, NULL),
        ('specialist_invite_failure', 'global', NULL, NULL, NULL),
        ('user_notification_state', 'global', NULL, NULL, NULL),
        ('event_outbox', 'local', NULL, NULL, NULL),
        ('route_fence', 'local', NULL, NULL, NULL),
        ('zr_database_identity', 'local', NULL, NULL, NULL)
$$;

CREATE TRIGGER zz_city_move_guard BEFORE INSERT OR UPDATE OR DELETE ON beauty_promo_code
    FOR EACH ROW EXECUTE FUNCTION city_move_guard();
CREATE TRIGGER zz_city_move_guard BEFORE INSERT OR UPDATE OR DELETE ON beauty_promo_redemption
    FOR EACH ROW EXECUTE FUNCTION city_move_guard();
CREATE TRIGGER zz_city_move_guard BEFORE INSERT OR UPDATE OR DELETE ON beauty_promo_ledger
    FOR EACH ROW EXECUTE FUNCTION city_move_guard();
