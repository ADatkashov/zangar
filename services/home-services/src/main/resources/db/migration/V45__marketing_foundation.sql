-- Marketing & Growth foundation (ADR 014). Expand-only: new tables only, nothing existing is altered.
-- Money is integer tenge (bigint) everywhere; no floating point. Money registers are append-only.

-- Backend-controlled feature flags for the marketing domain. A missing row means "off" (fail closed).
CREATE TABLE mkt_feature_flag (
    flag_key   text PRIMARY KEY CHECK (flag_key ~ '^[a-z][a-z0-9_.]{1,59}$'),
    enabled    boolean     NOT NULL DEFAULT false,
    updated_by text        NOT NULL DEFAULT 'system' CHECK (length(updated_by) BETWEEN 1 AND 128),
    updated_at timestamptz NOT NULL DEFAULT current_timestamp
);
INSERT INTO mkt_feature_flag (flag_key, enabled) VALUES
    ('marketing.campaigns', true), ('marketing.promo_codes', true), ('marketing.referrals', false),
    ('marketing.push', false), ('marketing.ads_paid', false), ('marketing.external_providers', false);

-- Campaigns shared by every service of the super app. partner_id NULL = platform (ZANGAR) campaign.
CREATE TABLE mkt_campaign (
    id                 uuid PRIMARY KEY,
    name               text        NOT NULL CHECK (length(btrim(name)) BETWEEN 1 AND 120),
    objective          text        NOT NULL CHECK (objective IN ('acquisition', 'activation', 'retention', 'winback', 'awareness', 'slot_fill')),
    channel            text        NOT NULL CHECK (channel IN ('in_app_banner', 'push', 'sms', 'email', 'referral', 'google_ads', 'meta_ads', 'tiktok_ads', 'influencer', 'offline_qr', 'organic')),
    status             text        NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT', 'SCHEDULED', 'ACTIVE', 'PAUSED', 'COMPLETED', 'ARCHIVED', 'CANCELLED', 'FAILED')),
    approval_status    text        NOT NULL DEFAULT 'not_submitted' CHECK (approval_status IN ('not_submitted', 'pending', 'approved', 'rejected')),
    services           text[]      NOT NULL DEFAULT ARRAY['home-services'],
    cities             text[]      NOT NULL DEFAULT ARRAY[]::text[],
    audience           jsonb       NOT NULL DEFAULT '{}'::jsonb CHECK (jsonb_typeof(audience) = 'object'),
    creative           jsonb       NOT NULL DEFAULT '{}'::jsonb CHECK (jsonb_typeof(creative) = 'object' AND pg_column_size(creative) <= 20000),
    landing_deep_link  text        CHECK (landing_deep_link IS NULL OR landing_deep_link ~ '^(zangar://|https://)[A-Za-z0-9._~:/?#@!$&''()*+,;=%-]{1,300}$'),
    starts_at          timestamptz,
    ends_at            timestamptz,
    budget_total_tenge bigint      NOT NULL DEFAULT 0 CHECK (budget_total_tenge >= 0),
    budget_daily_tenge bigint      NOT NULL DEFAULT 0 CHECK (budget_daily_tenge >= 0),
    funding_source     text        NOT NULL DEFAULT 'platform' CHECK (funding_source IN ('platform', 'partner')),
    partner_id         uuid        REFERENCES partner (id),
    failure_reason     text        CHECK (failure_reason IS NULL OR length(failure_reason) <= 300),
    created_by         text        NOT NULL CHECK (length(created_by) BETWEEN 1 AND 128),
    created_at         timestamptz NOT NULL DEFAULT current_timestamp,
    updated_at         timestamptz NOT NULL DEFAULT current_timestamp,
    CONSTRAINT mkt_campaign_period CHECK (ends_at IS NULL OR starts_at IS NULL OR ends_at > starts_at),
    CONSTRAINT mkt_campaign_daily_within_total CHECK (budget_total_tenge = 0 OR budget_daily_tenge <= budget_total_tenge),
    CONSTRAINT mkt_campaign_partner_funding CHECK (funding_source = 'platform' OR partner_id IS NOT NULL)
);
CREATE INDEX idx_mkt_campaign_status ON mkt_campaign (status, starts_at);
CREATE INDEX idx_mkt_campaign_partner ON mkt_campaign (partner_id, status) WHERE partner_id IS NOT NULL;

-- Append-only history of every campaign state change (who, from, to, why).
CREATE TABLE mkt_campaign_event (
    id             bigserial PRIMARY KEY,
    campaign_id    uuid        NOT NULL REFERENCES mkt_campaign (id),
    actor_subject  text        NOT NULL CHECK (length(actor_subject) BETWEEN 1 AND 128),
    action         text        NOT NULL CHECK (length(action) BETWEEN 1 AND 40),
    from_status    text,
    to_status      text,
    note           text        CHECK (note IS NULL OR length(note) <= 300),
    created_at     timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE INDEX idx_mkt_campaign_event ON mkt_campaign_event (campaign_id, id);

-- Promo codes. All discount maths happens on the server from these rows (see PromoCalculator).
CREATE TABLE mkt_promo_code (
    id                   uuid PRIMARY KEY,
    code                 text        NOT NULL CHECK (code ~ '^[A-Z0-9][A-Z0-9_-]{2,31}$'),
    kind                 text        NOT NULL CHECK (kind IN ('fixed', 'percent')),
    value                bigint      NOT NULL CHECK (value > 0),
    audience_rule        text        NOT NULL DEFAULT 'any' CHECK (audience_rule IN ('any', 'first_order', 'repeat_order')),
    service_code         text        CHECK (service_code IS NULL OR service_code ~ '^[a-z][a-z-]{1,39}$'),
    partner_id           uuid        REFERENCES partner (id),
    personal_subject     text        CHECK (personal_subject IS NULL OR length(personal_subject) BETWEEN 1 AND 128),
    min_order_tenge      bigint      NOT NULL DEFAULT 0 CHECK (min_order_tenge >= 0),
    max_discount_tenge   bigint      CHECK (max_discount_tenge IS NULL OR max_discount_tenge > 0),
    starts_at            timestamptz NOT NULL,
    ends_at              timestamptz NOT NULL,
    total_limit          integer     CHECK (total_limit IS NULL OR total_limit > 0),
    per_user_limit       integer     NOT NULL DEFAULT 1 CHECK (per_user_limit > 0),
    budget_tenge         bigint      CHECK (budget_tenge IS NULL OR budget_tenge > 0),
    reserved_tenge       bigint      NOT NULL DEFAULT 0 CHECK (reserved_tenge >= 0),
    spent_tenge          bigint      NOT NULL DEFAULT 0 CHECK (spent_tenge >= 0),
    funding              text        NOT NULL DEFAULT 'platform' CHECK (funding IN ('platform', 'partner', 'shared')),
    platform_share_bps   integer     NOT NULL DEFAULT 10000 CHECK (platform_share_bps BETWEEN 0 AND 10000),
    stackable            boolean     NOT NULL DEFAULT false,
    active               boolean     NOT NULL DEFAULT true,
    campaign_id          uuid        REFERENCES mkt_campaign (id),
    created_by           text        NOT NULL CHECK (length(created_by) BETWEEN 1 AND 128),
    created_at           timestamptz NOT NULL DEFAULT current_timestamp,
    deactivated_at       timestamptz,
    CONSTRAINT mkt_promo_period CHECK (ends_at > starts_at),
    CONSTRAINT mkt_promo_percent_range CHECK (kind <> 'percent' OR value BETWEEN 1 AND 100),
    CONSTRAINT mkt_promo_budget_within CHECK (budget_tenge IS NULL OR reserved_tenge + spent_tenge <= budget_tenge),
    CONSTRAINT mkt_promo_funding_share CHECK (
        (funding = 'platform' AND platform_share_bps = 10000) OR
        (funding = 'partner' AND platform_share_bps = 0) OR
        (funding = 'shared' AND platform_share_bps BETWEEN 1 AND 9999)),
    CONSTRAINT mkt_promo_partner_funding CHECK (funding = 'platform' OR partner_id IS NOT NULL)
);
CREATE UNIQUE INDEX mkt_promo_code_uq ON mkt_promo_code (code);
CREATE INDEX idx_mkt_promo_partner ON mkt_promo_code (partner_id) WHERE partner_id IS NOT NULL;

-- One row per order that uses a code. reserved -> redeemed | released | reversed. The row of an order is unique while live.
CREATE TABLE mkt_promo_redemption (
    id                    uuid PRIMARY KEY,
    promo_id              uuid        NOT NULL REFERENCES mkt_promo_code (id),
    order_id              uuid        NOT NULL REFERENCES booking_request (id),
    consumer_subject      text        NOT NULL CHECK (length(consumer_subject) BETWEEN 1 AND 128),
    status                text        NOT NULL CHECK (status IN ('reserved', 'redeemed', 'released', 'reversed')),
    order_amount_tenge    bigint      NOT NULL CHECK (order_amount_tenge > 0),
    discount_tenge        bigint      NOT NULL CHECK (discount_tenge > 0),
    platform_funded_tenge bigint      NOT NULL CHECK (platform_funded_tenge >= 0),
    partner_funded_tenge  bigint      NOT NULL CHECK (partner_funded_tenge >= 0),
    idempotency_key       text        CHECK (idempotency_key IS NULL OR length(idempotency_key) BETWEEN 1 AND 128),
    created_at            timestamptz NOT NULL DEFAULT current_timestamp,
    updated_at            timestamptz NOT NULL DEFAULT current_timestamp,
    CONSTRAINT mkt_redemption_split CHECK (platform_funded_tenge + partner_funded_tenge = discount_tenge),
    CONSTRAINT mkt_redemption_within_order CHECK (discount_tenge <= order_amount_tenge)
);
CREATE UNIQUE INDEX mkt_redemption_live_order_uq ON mkt_promo_redemption (order_id) WHERE status IN ('reserved', 'redeemed');
CREATE UNIQUE INDEX mkt_redemption_idem_uq ON mkt_promo_redemption (consumer_subject, idempotency_key) WHERE idempotency_key IS NOT NULL;
CREATE INDEX idx_mkt_redemption_user ON mkt_promo_redemption (promo_id, consumer_subject) WHERE status IN ('reserved', 'redeemed');

-- Immutable marketing money register. Corrections are new rows, never updates (enforced by trigger).
CREATE TABLE mkt_ledger_entry (
    id            bigserial PRIMARY KEY,
    promo_id      uuid        NOT NULL REFERENCES mkt_promo_code (id),
    redemption_id uuid        NOT NULL REFERENCES mkt_promo_redemption (id),
    kind          text        NOT NULL CHECK (kind IN ('reserve', 'redeem', 'release', 'reverse')),
    funding       text        NOT NULL CHECK (funding IN ('platform', 'partner')),
    amount_tenge  bigint      NOT NULL CHECK (amount_tenge > 0),
    created_at    timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE INDEX idx_mkt_ledger_redemption ON mkt_ledger_entry (redemption_id, id);

CREATE FUNCTION mkt_ledger_immutable() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'mkt_ledger_entry is append-only';
END;
$$;
CREATE TRIGGER mkt_ledger_no_update BEFORE UPDATE OR DELETE ON mkt_ledger_entry
    FOR EACH ROW EXECUTE FUNCTION mkt_ledger_immutable();

-- Versioned marketing event catalog; events are deduplicated by (name, dedupe_key).
CREATE TABLE mkt_event (
    id             bigserial PRIMARY KEY,
    name           text        NOT NULL CHECK (name ~ '^[a-z][a-z0-9_]{2,59}$'),
    schema_version integer     NOT NULL DEFAULT 1 CHECK (schema_version > 0),
    dedupe_key     text        NOT NULL CHECK (length(dedupe_key) BETWEEN 1 AND 160),
    subject_hash   text        CHECK (subject_hash IS NULL OR length(subject_hash) = 64),
    service        text        CHECK (service IS NULL OR length(service) <= 40),
    city           text        CHECK (city IS NULL OR length(city) <= 40),
    campaign_id    uuid        REFERENCES mkt_campaign (id),
    props          jsonb       NOT NULL DEFAULT '{}'::jsonb CHECK (jsonb_typeof(props) = 'object' AND pg_column_size(props) <= 4000),
    occurred_at    timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE UNIQUE INDEX mkt_event_dedupe_uq ON mkt_event (name, dedupe_key);
CREATE INDEX idx_mkt_event_name_time ON mkt_event (name, occurred_at);
CREATE INDEX idx_mkt_event_campaign ON mkt_event (campaign_id, name) WHERE campaign_id IS NOT NULL;
