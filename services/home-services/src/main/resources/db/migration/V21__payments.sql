-- Payments (stage 9): payment intents, provider-shaped events, and saved methods.
-- Amounts are integer tenge (the existing schema convention), computed server-side from the order.
-- The mock provider is DEV/TEST only (selected by zangar.payments.provider); saved methods then hold
-- mock test entries only — real card data never touches this database.

CREATE TABLE payment_intent (
    id               uuid PRIMARY KEY,
    order_id         uuid NOT NULL REFERENCES booking_request (id),
    consumer_subject text NOT NULL CHECK (length(consumer_subject) BETWEEN 1 AND 128),
    provider         text NOT NULL CHECK (length(provider) BETWEEN 1 AND 40),
    provider_ref     text,
    amount_tenge     integer NOT NULL CHECK (amount_tenge >= 0),
    commission_tenge integer NOT NULL DEFAULT 0 CHECK (commission_tenge >= 0),
    refunded_tenge   integer NOT NULL DEFAULT 0 CHECK (refunded_tenge >= 0),
    status           text NOT NULL CHECK (status IN ('created', 'processing', 'succeeded', 'failed', 'cancelled', 'refunded', 'partially_refunded')),
    currency         text NOT NULL DEFAULT 'KZT' CHECK (length(currency) BETWEEN 1 AND 8),
    idempotency_key  text CHECK (idempotency_key IS NULL OR length(idempotency_key) BETWEEN 1 AND 128),
    created_at       timestamptz NOT NULL DEFAULT current_timestamp,
    updated_at       timestamptz NOT NULL DEFAULT current_timestamp,
    CONSTRAINT payment_refund_within_amount CHECK (refunded_tenge <= amount_tenge)
);

-- One idempotent creation per consumer key, and at most one live attempt per order.
CREATE UNIQUE INDEX payment_intent_idempotency_uq ON payment_intent (consumer_subject, idempotency_key) WHERE idempotency_key IS NOT NULL;
CREATE UNIQUE INDEX payment_intent_active_order_uq ON payment_intent (order_id) WHERE status IN ('created', 'processing');

-- Append-only provider-shaped events (the same shape a real PSP webhook will land in).
CREATE TABLE payment_event (
    id         uuid PRIMARY KEY,
    intent_id  uuid NOT NULL REFERENCES payment_intent (id),
    type       text NOT NULL CHECK (length(type) BETWEEN 1 AND 60),
    payload    jsonb NOT NULL DEFAULT '{}'::jsonb,
    created_at timestamptz NOT NULL DEFAULT current_timestamp
);

-- Saved methods: mock entries in DEV/TEST; a real PSP tokenization contract replaces this later.
CREATE TABLE payment_method (
    id               uuid PRIMARY KEY,
    consumer_subject text NOT NULL CHECK (length(consumer_subject) BETWEEN 1 AND 128),
    provider         text NOT NULL CHECK (length(provider) BETWEEN 1 AND 40),
    brand            text NOT NULL CHECK (length(brand) BETWEEN 1 AND 40),
    last4            text NOT NULL CHECK (last4 ~ '^\d{4}$'),
    is_default       boolean NOT NULL DEFAULT false,
    created_at       timestamptz NOT NULL DEFAULT current_timestamp
);

CREATE UNIQUE INDEX payment_method_one_default_uq ON payment_method (consumer_subject) WHERE is_default;
