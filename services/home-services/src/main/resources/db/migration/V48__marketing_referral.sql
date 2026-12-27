-- Referral program. No reward for registration alone: a reward needs the referee's first completed order of at least min_order_tenge.
-- Rewards are delivered as personal promo codes (V45), so discount maths, budget and ledger stay in one place.
CREATE TABLE mkt_referral_program (
    id                      smallint PRIMARY KEY CHECK (id = 1),
    referrer_reward_tenge   bigint  NOT NULL DEFAULT 0 CHECK (referrer_reward_tenge >= 0),
    referee_reward_tenge    bigint  NOT NULL DEFAULT 0 CHECK (referee_reward_tenge >= 0),
    min_order_tenge         bigint  NOT NULL DEFAULT 0 CHECK (min_order_tenge >= 0),
    max_rewarded_per_referrer integer NOT NULL DEFAULT 10 CHECK (max_rewarded_per_referrer BETWEEN 1 AND 1000),
    reward_valid_days       integer NOT NULL DEFAULT 30 CHECK (reward_valid_days BETWEEN 1 AND 365),
    updated_by              text    NOT NULL DEFAULT 'system',
    updated_at              timestamptz NOT NULL DEFAULT current_timestamp
);
INSERT INTO mkt_referral_program (id) VALUES (1);

CREATE TABLE mkt_referral_code (
    consumer_subject text PRIMARY KEY CHECK (length(consumer_subject) BETWEEN 1 AND 128),
    code             text NOT NULL UNIQUE CHECK (code ~ '^[A-Z0-9]{8}$'),
    created_at       timestamptz NOT NULL DEFAULT current_timestamp
);

-- One row per referred user; a referee can have only one referrer, and never themselves.
CREATE TABLE mkt_referral (
    id                  uuid PRIMARY KEY,
    referrer_subject    text NOT NULL CHECK (length(referrer_subject) BETWEEN 1 AND 128),
    referee_subject     text NOT NULL UNIQUE CHECK (length(referee_subject) BETWEEN 1 AND 128),
    status              text NOT NULL DEFAULT 'ATTACHED' CHECK (status IN ('ATTACHED', 'REWARDED', 'REVOKED')),
    qualifying_order_id uuid,
    revoke_reason       text CHECK (revoke_reason IS NULL OR length(revoke_reason) <= 300),
    created_at          timestamptz NOT NULL DEFAULT current_timestamp,
    qualified_at        timestamptz,
    CONSTRAINT mkt_referral_not_self CHECK (referrer_subject <> referee_subject)
);
CREATE INDEX idx_mkt_referral_referrer ON mkt_referral (referrer_subject, status);

CREATE TABLE mkt_referral_reward (
    id           uuid PRIMARY KEY,
    referral_id  uuid NOT NULL REFERENCES mkt_referral (id),
    role         text NOT NULL CHECK (role IN ('referrer', 'referee')),
    beneficiary  text NOT NULL,
    promo_id     uuid NOT NULL REFERENCES mkt_promo_code (id),
    amount_tenge bigint NOT NULL CHECK (amount_tenge > 0),
    created_at   timestamptz NOT NULL DEFAULT current_timestamp,
    UNIQUE (referral_id, role)
);

CREATE FUNCTION mkt_referral_reward_immutable() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'mkt_referral_reward is append-only';
END;
$$;
CREATE TRIGGER mkt_referral_reward_no_update BEFORE UPDATE OR DELETE ON mkt_referral_reward
    FOR EACH ROW EXECUTE FUNCTION mkt_referral_reward_immutable();
