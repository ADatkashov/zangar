CREATE TABLE business_application (
    id uuid PRIMARY KEY,
    subject text NOT NULL UNIQUE CHECK (length(subject) BETWEEN 1 AND 128),
    status text NOT NULL DEFAULT 'DRAFT'
        CHECK (status IN ('DRAFT', 'SUBMITTED', 'UNDER_REVIEW', 'APPROVED', 'REJECTED', 'ACTIVE')),
    first_name text,
    last_name text,
    patronymic text,
    email text,
    position text,
    accepted_policy text,
    accepted_at timestamptz,
    legal_form text CHECK (legal_form IN ('LLP', 'SOLE_TRADER')),
    registration_number text CHECK (registration_number ~ '^[0-9]{12}$'),
    official_name text,
    sector text CHECK (sector ~ '^[a-z-]{1,64}$'),
    trade_name text,
    description text CHECK (char_length(description) <= 300),
    city text REFERENCES city (slug),
    address text,
    phone text,
    whatsapp text,
    logo_key text,
    submitted_at timestamptz,
    submission_id uuid,
    rejection_reason text,
    corrections text,
    correction_stage text CHECK (correction_stage IN ('representative', 'company', 'profile')),
    partner_id uuid UNIQUE REFERENCES partner (id),
    CHECK ((status = 'ACTIVE') = (partner_id IS NOT NULL))
);

-- Unreviewed drafts cannot reserve a company identifier.
CREATE UNIQUE INDEX uq_business_application_claim ON business_application (registration_number)
    WHERE status IN ('SUBMITTED', 'UNDER_REVIEW', 'APPROVED', 'ACTIVE');
CREATE INDEX ix_business_moderation ON business_application (status, submitted_at DESC);

CREATE TABLE business_application_event (
    id uuid PRIMARY KEY,
    application_id uuid NOT NULL REFERENCES business_application (id),
    actor_subject text NOT NULL,
    status text NOT NULL CHECK (status IN ('DRAFT', 'SUBMITTED', 'UNDER_REVIEW', 'APPROVED', 'REJECTED', 'ACTIVE')),
    occurred_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    reason text,
    corrections text,
    correction_stage text CHECK (correction_stage IN ('representative', 'company', 'profile')),
    idempotency_key uuid,
    UNIQUE (application_id, idempotency_key)
);
CREATE INDEX ix_business_application_timeline ON business_application_event (application_id, occurred_at, id);
