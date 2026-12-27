-- Marketing consent (opt-in, default OFF), delivery preferences and audience segments. Expand-only: new tables.
-- Consent history is append-only evidence of who agreed to what and when; subjects are stored hashed in the history.

CREATE TABLE mkt_consent (
    subject    text        NOT NULL CHECK (length(subject) BETWEEN 1 AND 128),
    channel    text        NOT NULL CHECK (channel IN ('push', 'sms', 'email')),
    granted    boolean     NOT NULL,
    updated_at timestamptz NOT NULL DEFAULT current_timestamp,
    PRIMARY KEY (subject, channel)
);

CREATE TABLE mkt_consent_event (
    id           bigserial PRIMARY KEY,
    subject_hash text        NOT NULL CHECK (length(subject_hash) = 64),
    channel      text        NOT NULL CHECK (channel IN ('push', 'sms', 'email')),
    granted      boolean     NOT NULL,
    source       text        NOT NULL CHECK (source IN ('app_settings', 'onboarding', 'control')),
    created_at   timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE INDEX idx_mkt_consent_event_subject ON mkt_consent_event (subject_hash, id);

CREATE FUNCTION mkt_consent_event_immutable() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'mkt_consent_event is append-only' USING ERRCODE = '23000';
END $$;
CREATE TRIGGER mkt_consent_event_append_only BEFORE UPDATE OR DELETE ON mkt_consent_event
    FOR EACH ROW EXECUTE FUNCTION mkt_consent_event_immutable();

-- Quiet hours are minutes after local midnight (Asia/Almaty); the window may wrap midnight.
CREATE TABLE mkt_delivery_pref (
    subject            text PRIMARY KEY CHECK (length(subject) BETWEEN 1 AND 128),
    quiet_start_minute smallint    NOT NULL DEFAULT 1260 CHECK (quiet_start_minute BETWEEN 0 AND 1439),
    quiet_end_minute   smallint    NOT NULL DEFAULT 540 CHECK (quiet_end_minute BETWEEN 0 AND 1439),
    max_per_week       smallint    NOT NULL DEFAULT 3 CHECK (max_per_week BETWEEN 0 AND 7),
    updated_at         timestamptz NOT NULL DEFAULT current_timestamp
);

-- Rule-based audiences. The rule is a validated whitelist DSL (see SegmentRule); Control only ever sees counts.
CREATE TABLE mkt_segment (
    id         uuid PRIMARY KEY,
    name       text        NOT NULL CHECK (length(btrim(name)) BETWEEN 1 AND 120),
    rule       jsonb       NOT NULL CHECK (jsonb_typeof(rule) = 'object' AND pg_column_size(rule) <= 4000),
    active     boolean     NOT NULL DEFAULT true,
    created_by text        NOT NULL CHECK (length(created_by) BETWEEN 1 AND 128),
    created_at timestamptz NOT NULL DEFAULT current_timestamp,
    updated_at timestamptz NOT NULL DEFAULT current_timestamp
);
