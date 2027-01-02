-- Feature flags platform service (ADR-023, fulfils ADR-008 point 8). Backend-controlled flags:
-- a missing row means "off" (fail closed), the same semantics as the marketing flags in home-services.
CREATE TABLE feature_flag (
    flag_key   text PRIMARY KEY CHECK (flag_key ~ '^[a-z][a-z0-9_.]{1,59}$'),
    enabled    boolean     NOT NULL DEFAULT false,
    updated_by text        NOT NULL DEFAULT 'system' CHECK (length(updated_by) BETWEEN 1 AND 128),
    updated_at timestamptz NOT NULL DEFAULT current_timestamp
);

-- Append-only audit of control toggles: every PUT writes one row in the same transaction.
CREATE TABLE feature_flag_audit (
    id               uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
    flag_key         text        NOT NULL CHECK (flag_key ~ '^[a-z][a-z0-9_.]{1,59}$'),
    enabled          boolean     NOT NULL,
    previous_enabled boolean,
    actor_subject    text        NOT NULL CHECK (length(actor_subject) BETWEEN 1 AND 128),
    created_at       timestamptz NOT NULL DEFAULT current_timestamp
);

-- First consumer: the Beauty partner cabinet (services/beauty gates /api/v1/partner/** on this key).
INSERT INTO feature_flag (flag_key, enabled, updated_by) VALUES ('beauty.partner_cabinet', true, 'system');
