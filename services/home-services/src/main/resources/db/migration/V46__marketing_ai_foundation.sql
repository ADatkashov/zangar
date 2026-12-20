-- AI Marketing foundation (ADR 014, AI layer). Expand-only. AI is advisory: nothing here is on the order or payment path.
-- Money is integer micro-USD for provider cost and integer tenge for ad spend limits.

-- Single-row owner configuration. Defaults are the safest: level 2 (drafts only), no external operations, no autopilot.
CREATE TABLE mkt_ai_setting (
    id                       smallint PRIMARY KEY CHECK (id = 1),
    autonomy_level           smallint    NOT NULL DEFAULT 2 CHECK (autonomy_level BETWEEN 0 AND 4),
    emergency_stop           boolean     NOT NULL DEFAULT false,
    external_ops_enabled     boolean     NOT NULL DEFAULT false,
    autopilot_enabled        boolean     NOT NULL DEFAULT false,
    monthly_limit_micro_usd  bigint      NOT NULL DEFAULT 0 CHECK (monthly_limit_micro_usd >= 0),
    max_daily_spend_tenge    bigint      NOT NULL DEFAULT 0 CHECK (max_daily_spend_tenge >= 0),
    max_total_spend_tenge    bigint      NOT NULL DEFAULT 0 CHECK (max_total_spend_tenge >= 0),
    updated_by               text        NOT NULL DEFAULT 'system' CHECK (length(updated_by) BETWEEN 1 AND 128),
    updated_at               timestamptz NOT NULL DEFAULT current_timestamp,
    CONSTRAINT mkt_ai_setting_level_ops CHECK (autonomy_level >= 3 OR (NOT external_ops_enabled AND NOT autopilot_enabled))
);
INSERT INTO mkt_ai_setting (id) VALUES (1);

INSERT INTO mkt_feature_flag (flag_key, enabled) VALUES ('marketing.ai', false)
    ON CONFLICT (flag_key) DO NOTHING;

-- One row per assistant request: what was asked (redacted), which prompt version and provider answered, and what it produced.
CREATE TABLE mkt_ai_run (
    id               uuid PRIMARY KEY,
    purpose          text        NOT NULL CHECK (purpose ~ '^[a-z][a-z_]{2,39}$'),
    prompt_id        text        NOT NULL,
    prompt_version   integer     NOT NULL CHECK (prompt_version > 0),
    provider         text        NOT NULL,
    model            text        NOT NULL,
    mock             boolean     NOT NULL,
    status           text        NOT NULL CHECK (status IN ('SUCCEEDED', 'REJECTED', 'FAILED')),
    failure_code     text        CHECK (failure_code IS NULL OR length(failure_code) <= 60),
    injection_flag   boolean     NOT NULL DEFAULT false,
    brief_redacted   text        NOT NULL CHECK (length(brief_redacted) <= 2000),
    campaign_id      uuid        REFERENCES mkt_campaign (id),
    requested_by     text        NOT NULL CHECK (length(requested_by) BETWEEN 1 AND 128),
    created_at       timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE INDEX idx_mkt_ai_run_created ON mkt_ai_run (created_at DESC);

-- Append-only usage register; cost is integer micro-USD, estimated apart from billed totals by provider invoices.
CREATE TABLE mkt_ai_usage (
    id             bigserial PRIMARY KEY,
    run_id         uuid        NOT NULL REFERENCES mkt_ai_run (id),
    provider       text        NOT NULL,
    model          text        NOT NULL,
    input_tokens   integer     NOT NULL CHECK (input_tokens >= 0),
    output_tokens  integer     NOT NULL CHECK (output_tokens >= 0),
    cost_micro_usd bigint      NOT NULL CHECK (cost_micro_usd >= 0),
    created_at     timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE INDEX idx_mkt_ai_usage_created ON mkt_ai_usage (created_at);

CREATE FUNCTION mkt_ai_usage_immutable() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'mkt_ai_usage is append-only';
END;
$$;
CREATE TRIGGER mkt_ai_usage_no_update BEFORE UPDATE OR DELETE ON mkt_ai_usage
    FOR EACH ROW EXECUTE FUNCTION mkt_ai_usage_immutable();
