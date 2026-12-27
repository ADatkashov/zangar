-- Direct Payment Mode (ADR 019): the client pays the business outside ZANGAR; the service only records
-- statements made by people. Existing rows are provider-driven payments and keep mode 'online'.

ALTER TABLE payment_intent
    ADD COLUMN mode              text NOT NULL DEFAULT 'online' CHECK (mode IN ('direct', 'online')),
    ADD COLUMN method            text CHECK (method IN ('kaspi_qr', 'remote', 'cash', 'card_pos', 'other')),
    ADD COLUMN instructions      text CHECK (length(instructions) <= 500),
    ADD COLUMN claimed_at        timestamptz,
    ADD COLUMN confirmed_at      timestamptz,
    ADD COLUMN confirmed_by      text CHECK (length(confirmed_by) BETWEEN 1 AND 128),
    ADD COLUMN confirmed_by_role text CHECK (confirmed_by_role IN ('business', 'specialist')),
    ADD COLUMN rejected_at       timestamptz,
    ADD COLUMN rejection_reason  text CHECK (length(rejection_reason) <= 500);

-- No commission, no platform money, and no "paid" without a named business-side confirmation.
ALTER TABLE payment_intent
    ADD CONSTRAINT payment_direct_no_commission CHECK (mode <> 'direct'
        OR (commission_tenge = 0 AND commission_bps IS NOT DISTINCT FROM 0 AND method IS NOT NULL AND provider = 'direct')),
    ADD CONSTRAINT payment_direct_confirmed CHECK (mode <> 'direct' OR status NOT IN ('succeeded', 'partially_refunded', 'refunded')
        OR (confirmed_at IS NOT NULL AND confirmed_by IS NOT NULL AND confirmed_by_role IS NOT NULL));

CREATE INDEX payment_intent_partner_idx ON payment_intent (settlement_partner_id, created_at DESC);

CREATE FUNCTION payment_intent_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.order_id <> OLD.order_id OR NEW.amount_tenge <> OLD.amount_tenge OR NEW.mode <> OLD.mode
       OR NEW.provider <> OLD.provider OR NEW.commission_tenge <> OLD.commission_tenge
       OR NEW.commission_bps IS DISTINCT FROM OLD.commission_bps OR NEW.created_at <> OLD.created_at
       OR NEW.settlement_partner_id IS DISTINCT FROM OLD.settlement_partner_id THEN
        RAISE EXCEPTION 'payment financial terms are immutable';
    END IF;
    IF NEW.refunded_tenge < OLD.refunded_tenge
       OR (OLD.status IN ('succeeded', 'partially_refunded', 'refunded')
           AND NEW.status NOT IN ('succeeded', 'partially_refunded', 'refunded'))
       OR (OLD.confirmed_at IS NOT NULL AND (NEW.confirmed_at IS DISTINCT FROM OLD.confirmed_at
           OR NEW.confirmed_by IS DISTINCT FROM OLD.confirmed_by OR NEW.method IS DISTINCT FROM OLD.method)) THEN
        RAISE EXCEPTION 'a recorded payment cannot be undone';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER payment_intent_guard BEFORE UPDATE ON payment_intent FOR EACH ROW EXECUTE FUNCTION payment_intent_guard();

CREATE FUNCTION payment_history_immutable() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION '% is append-only', TG_TABLE_NAME;
END;
$$;
CREATE TRIGGER payment_event_append_only BEFORE UPDATE OR DELETE ON payment_event
    FOR EACH ROW EXECUTE FUNCTION payment_history_immutable();

-- What the business accepts; no row at all means cash only.
CREATE TABLE partner_payment_method (
    partner_id   uuid        NOT NULL REFERENCES partner (id),
    kind         text        NOT NULL CHECK (kind IN ('kaspi_qr', 'remote', 'cash', 'card_pos', 'other')),
    enabled      boolean     NOT NULL,
    instructions text        CHECK (length(instructions) <= 500),
    updated_by   text        NOT NULL CHECK (length(updated_by) BETWEEN 1 AND 128),
    updated_at   timestamptz NOT NULL DEFAULT current_timestamp,
    PRIMARY KEY (partner_id, kind)
);

-- Specialists the owner allowed to confirm receipt of money.
CREATE TABLE payment_collector (
    specialist_id uuid        PRIMARY KEY REFERENCES specialist (id),
    partner_id    uuid        NOT NULL REFERENCES partner (id),
    granted_by    text        NOT NULL CHECK (length(granted_by) BETWEEN 1 AND 128),
    granted_at    timestamptz NOT NULL DEFAULT current_timestamp
);

CREATE TABLE payment_settings_audit (
    id         bigserial   PRIMARY KEY,
    partner_id uuid        NOT NULL REFERENCES partner (id),
    actor      text        NOT NULL,
    action     text        NOT NULL CHECK (action IN ('methods_changed', 'collector_granted', 'collector_revoked')),
    detail     jsonb       NOT NULL DEFAULT '{}'::jsonb,
    created_at timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE TRIGGER payment_settings_audit_append_only BEFORE UPDATE OR DELETE ON payment_settings_audit
    FOR EACH ROW EXECUTE FUNCTION payment_history_immutable();

-- Money returned outside ZANGAR. It counts (refunded_tenge) only once confirmed.
CREATE TABLE payment_return (
    id                uuid        PRIMARY KEY,
    intent_id         uuid        NOT NULL REFERENCES payment_intent (id),
    amount_tenge      integer     NOT NULL CHECK (amount_tenge > 0),
    reason            text        NOT NULL CHECK (length(reason) BETWEEN 1 AND 500),
    state             text        NOT NULL CHECK (state IN ('requested', 'sent', 'confirmed', 'rejected', 'cancelled')),
    method            text        CHECK (method IN ('kaspi_qr', 'remote', 'cash', 'card_pos', 'other')),
    requested_by_role text        NOT NULL CHECK (requested_by_role IN ('business', 'control')),
    requested_by      text        NOT NULL,
    request_key       uuid,
    dispute_id        uuid        REFERENCES dispute (id),
    created_at        timestamptz NOT NULL DEFAULT current_timestamp,
    sent_at           timestamptz,
    closed_at         timestamptz,
    closed_by         text,
    closed_by_role    text        CHECK (closed_by_role IN ('consumer', 'control')),
    close_note        text        CHECK (length(close_note) <= 500)
);
CREATE INDEX payment_return_intent_idx ON payment_return (intent_id, created_at);
CREATE INDEX payment_return_open_idx ON payment_return (state, created_at) WHERE state IN ('requested', 'sent', 'rejected');
CREATE UNIQUE INDEX payment_return_key_uq ON payment_return (intent_id, request_key) WHERE request_key IS NOT NULL;
