-- Marketing budgets, real advertising spend, owner confirmation and Emergency Stop. Expand-only: new tables only.
-- Money is integer tenge. A missing limit row means a budget of 0 KZT, so paid advertising is blocked by default.

-- The plan: one limit per scope and calendar month (month = its first day, business time zone).
CREATE TABLE mkt_budget_limit (
    scope        text        NOT NULL CHECK (scope IN ('global', 'city', 'service', 'channel', 'campaign')),
    scope_key    text        NOT NULL CHECK (length(scope_key) <= 40),
    month        date        NOT NULL CHECK (extract(day FROM month) = 1),
    amount_tenge bigint      NOT NULL CHECK (amount_tenge >= 0),
    updated_by   text        NOT NULL CHECK (length(updated_by) BETWEEN 1 AND 128),
    updated_at   timestamptz NOT NULL DEFAULT current_timestamp,
    PRIMARY KEY (scope, scope_key, month),
    CONSTRAINT mkt_budget_global_key CHECK ((scope = 'global') = (scope_key = ''))
);

-- Real advertising spend. Corrections are new rows that point at the original entry; nothing is edited.
CREATE TABLE mkt_ad_spend (
    id              bigserial PRIMARY KEY,
    spent_on        date        NOT NULL,
    amount_tenge    bigint      NOT NULL CHECK (amount_tenge <> 0),
    channel         text        NOT NULL CHECK (channel IN ('google_ads', 'meta_ads', 'tiktok_ads', 'influencer')),
    campaign_id     uuid        REFERENCES mkt_campaign (id),
    city            text        CHECK (city IS NULL OR city ~ '^[a-z][a-z-]{1,39}$'),
    service         text        CHECK (service IS NULL OR service ~ '^[a-z][a-z-]{1,39}$'),
    source          text        NOT NULL CHECK (source IN ('manual', 'provider')),
    source_note     text        NOT NULL CHECK (length(btrim(source_note)) BETWEEN 3 AND 300),
    corrects_id     bigint      REFERENCES mkt_ad_spend (id),
    idempotency_key text        NOT NULL UNIQUE CHECK (length(idempotency_key) BETWEEN 8 AND 100),
    created_by      text        NOT NULL CHECK (length(created_by) BETWEEN 1 AND 128),
    created_at      timestamptz NOT NULL DEFAULT current_timestamp,
    CONSTRAINT mkt_ad_spend_negative_is_correction CHECK (amount_tenge > 0 OR corrects_id IS NOT NULL)
);
CREATE INDEX idx_mkt_ad_spend_date ON mkt_ad_spend (spent_on);
CREATE INDEX idx_mkt_ad_spend_campaign ON mkt_ad_spend (campaign_id) WHERE campaign_id IS NOT NULL;
CREATE INDEX idx_mkt_ad_spend_corrects ON mkt_ad_spend (corrects_id) WHERE corrects_id IS NOT NULL;

-- Owner confirmation of the spend of one version of one paid campaign. content_hash changes with every edit.
CREATE TABLE mkt_spend_confirmation (
    id           uuid PRIMARY KEY,
    campaign_id  uuid        NOT NULL REFERENCES mkt_campaign (id),
    content_hash text        NOT NULL CHECK (length(content_hash) = 64),
    amount_tenge bigint      NOT NULL CHECK (amount_tenge > 0),
    note         text        CHECK (note IS NULL OR length(note) <= 300),
    confirmed_by text        NOT NULL CHECK (length(confirmed_by) BETWEEN 1 AND 128),
    confirmed_at timestamptz NOT NULL DEFAULT current_timestamp,
    UNIQUE (campaign_id, content_hash)
);

-- Append-only journal of every budget change, spend confirmation and emergency stop switch.
CREATE TABLE mkt_budget_journal (
    id               bigserial PRIMARY KEY,
    action           text        NOT NULL CHECK (action IN ('budget_set', 'spend_confirmed', 'emergency_engaged', 'emergency_released')),
    scope            text,
    scope_key        text,
    month            date,
    campaign_id      uuid        REFERENCES mkt_campaign (id),
    old_amount_tenge bigint,
    new_amount_tenge bigint,
    note             text        CHECK (note IS NULL OR length(note) <= 300),
    actor_subject    text        NOT NULL CHECK (length(actor_subject) BETWEEN 1 AND 128),
    created_at       timestamptz NOT NULL DEFAULT current_timestamp
);

-- The one Emergency Stop switch. The row is also the lock that orders campaign launches against budget changes.
CREATE TABLE mkt_emergency_stop (
    id         smallint PRIMARY KEY CHECK (id = 1),
    engaged    boolean     NOT NULL DEFAULT false,
    reason     text        CHECK (reason IS NULL OR length(reason) <= 300),
    changed_by text        NOT NULL DEFAULT 'system' CHECK (length(changed_by) BETWEEN 1 AND 128),
    changed_at timestamptz NOT NULL DEFAULT current_timestamp
);
INSERT INTO mkt_emergency_stop (id) VALUES (1);

CREATE FUNCTION mkt_budget_append_only() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION '% is append-only', TG_TABLE_NAME;
END;
$$;
CREATE TRIGGER mkt_ad_spend_immutable BEFORE UPDATE OR DELETE ON mkt_ad_spend
    FOR EACH ROW EXECUTE FUNCTION mkt_budget_append_only();
CREATE TRIGGER mkt_spend_confirmation_immutable BEFORE UPDATE OR DELETE ON mkt_spend_confirmation
    FOR EACH ROW EXECUTE FUNCTION mkt_budget_append_only();
CREATE TRIGGER mkt_budget_journal_immutable BEFORE UPDATE OR DELETE ON mkt_budget_journal
    FOR EACH ROW EXECUTE FUNCTION mkt_budget_append_only();
