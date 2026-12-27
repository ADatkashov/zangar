-- Append-only. Each scope can have independent schedules. A withdrawal supersedes
-- a schedule at its original start. The rate used at checkout never depends on later edits.
CREATE TABLE commission_rule (
    revision bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    request_id uuid NOT NULL UNIQUE,
    tier text NOT NULL CHECK (tier IN ('global','home-services','city','category','partner','promo','grace')),
    partner_id uuid REFERENCES partner(id),
    category_id uuid REFERENCES service_category(id),
    city text CHECK (city ~ '^[a-z][a-z-]{1,39}$'),
    starts_at timestamptz NOT NULL,
    ends_at timestamptz,
    enabled boolean NOT NULL,
    bps integer NOT NULL CHECK (bps BETWEEN 0 AND 10000),
    previous_bps integer,
    reason text NOT NULL CHECK (length(trim(reason)) BETWEEN 1 AND 500),
    actor text NOT NULL,
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    CHECK (ends_at IS NULL OR ends_at > starts_at),
    CHECK (tier <> 'grace' OR bps = 0),
    CHECK (tier NOT IN ('promo','grace') OR ends_at IS NOT NULL),
    CHECK (tier IN ('promo','grace') OR
           ((tier='partner') = (partner_id IS NOT NULL)
            AND (tier='city') = (city IS NOT NULL)
            AND (tier='category') = (category_id IS NOT NULL)))
);
ALTER TABLE payment_intent ADD COLUMN commission_revision bigint REFERENCES commission_rule(revision);
