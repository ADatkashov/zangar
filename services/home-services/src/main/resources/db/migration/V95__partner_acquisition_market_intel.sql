-- Partner acquisition CRM and market intelligence (ADR-014). Expand-only: new tables, nothing existing changes.
-- mkt_partner_lead holds the only personal data here (a business contact); erasure anonymises it. History tables are
-- append-only and carry codes and operator subjects only, so erasure never has to rewrite them.
CREATE TABLE mkt_partner_lead (
    id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    lead_type         text        NOT NULL CHECK (lead_type IN ('company', 'service_organisation', 'beauty_salon', 'individual_specialist')),
    direction         text        NOT NULL CHECK (direction IN ('home-services', 'beauty')),
    city              text        NOT NULL REFERENCES city (slug),
    source            text        NOT NULL CHECK (source IN ('inbound_request', 'referral', 'partner_recommendation', 'website',
                                  'event', 'field_visit', 'public_business_listing', 'other')),
    manager_subject   text        NOT NULL CHECK (length(manager_subject) BETWEEN 1 AND 128),
    stage             text        NOT NULL DEFAULT 'NEW_LEAD' CHECK (stage IN ('NEW_LEAD', 'CONTACTED', 'INTERESTED', 'REGISTERED',
                                  'ONBOARDING', 'ACTIVE', 'RETAINED', 'LOST')),
    lost_reason       text        CHECK (lost_reason IN ('not_interested', 'no_response', 'terms', 'competitor', 'not_eligible',
                                  'duplicate', 'objected_to_contact', 'other')),
    lost_from_stage   text        CHECK (lost_from_stage IN ('NEW_LEAD', 'CONTACTED', 'INTERESTED', 'REGISTERED', 'ONBOARDING',
                                  'ACTIVE', 'RETAINED')),
    organisation_name text        CHECK (length(organisation_name) BETWEEN 1 AND 120),
    contact_name      text        CHECK (length(contact_name) BETWEEN 1 AND 120),
    contact_phone     text        CHECK (length(contact_phone) BETWEEN 7 AND 20),
    contact_email     text        CHECK (length(contact_email) BETWEEN 3 AND 254),
    consent_note      text        CHECK (length(consent_note) BETWEEN 1 AND 500),
    next_action       text        CHECK (length(next_action) BETWEEN 1 AND 200),
    next_action_due   date,
    retention_until   date        NOT NULL,
    -- Links are validated by the service and deliberately carry no foreign key: these tables are only read here.
    application_id    uuid,
    partner_id        uuid,
    created_by        text        NOT NULL,
    created_at        timestamptz NOT NULL DEFAULT current_timestamp,
    updated_at        timestamptz NOT NULL DEFAULT current_timestamp,
    erased_at         timestamptz,
    erased_by         text,
    CHECK ((stage = 'LOST') = (lost_reason IS NOT NULL)),
    CHECK ((stage = 'LOST') = (lost_from_stage IS NOT NULL)),
    CHECK (erased_at IS NULL OR num_nonnulls(organisation_name, contact_name, contact_phone, contact_email, consent_note,
                                             next_action, application_id, partner_id) = 0),
    CHECK (erased_at IS NOT NULL OR (contact_name IS NOT NULL AND consent_note IS NOT NULL
                                     AND num_nonnulls(contact_phone, contact_email) > 0))
);
CREATE INDEX ix_mkt_partner_lead_stage ON mkt_partner_lead (stage, created_at DESC);
CREATE INDEX ix_mkt_partner_lead_manager ON mkt_partner_lead (manager_subject, next_action_due);
CREATE INDEX ix_mkt_partner_lead_retention ON mkt_partner_lead (retention_until) WHERE erased_at IS NULL;
CREATE UNIQUE INDEX uq_mkt_partner_lead_application ON mkt_partner_lead (application_id) WHERE application_id IS NOT NULL;
CREATE UNIQUE INDEX uq_mkt_partner_lead_partner ON mkt_partner_lead (partner_id) WHERE partner_id IS NOT NULL;

CREATE TABLE mkt_partner_stage_event (
    id          bigserial PRIMARY KEY,
    lead_id     uuid        NOT NULL REFERENCES mkt_partner_lead (id),
    from_stage  text,
    to_stage    text        NOT NULL,
    lost_reason text,
    actor       text        NOT NULL,
    occurred_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX ix_mkt_partner_stage_event ON mkt_partner_stage_event (lead_id, id);

CREATE TABLE mkt_partner_contact_event (
    id          bigserial PRIMARY KEY,
    lead_id     uuid        NOT NULL REFERENCES mkt_partner_lead (id),
    channel     text        NOT NULL CHECK (channel IN ('phone', 'email', 'messenger', 'meeting', 'other')),
    outcome     text        NOT NULL CHECK (outcome IN ('no_answer', 'reached', 'interested', 'not_interested', 'follow_up')),
    actor       text        NOT NULL,
    occurred_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX ix_mkt_partner_contact_event ON mkt_partner_contact_event (lead_id, id);

CREATE FUNCTION mkt_partner_history_immutable() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION '% is append-only', TG_TABLE_NAME USING ERRCODE = '23000';
END $$;
CREATE TRIGGER mkt_partner_stage_event_append_only BEFORE UPDATE OR DELETE ON mkt_partner_stage_event
    FOR EACH ROW EXECUTE FUNCTION mkt_partner_history_immutable();
CREATE TRIGGER mkt_partner_contact_event_append_only BEFORE UPDATE OR DELETE ON mkt_partner_contact_event
    FOR EACH ROW EXECUTE FUNCTION mkt_partner_history_immutable();

-- Market intelligence. No row is seeded: every fact must be entered by a person with its source.
CREATE TABLE mkt_competitor (
    id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name        text        NOT NULL CHECK (length(name) BETWEEN 1 AND 120),
    direction   text        CHECK (direction IN ('home-services', 'beauty')), -- NULL: more than one direction
    website_url text        CHECK (website_url ~ '^https?://' AND length(website_url) <= 500),
    note        text        CHECK (length(note) <= 500),
    active      boolean     NOT NULL DEFAULT true,
    created_by  text        NOT NULL,
    created_at  timestamptz NOT NULL DEFAULT current_timestamp,
    updated_at  timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE UNIQUE INDEX uq_mkt_competitor_name ON mkt_competitor (lower(name));

CREATE TABLE mkt_market_observation (
    id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    competitor_id uuid        REFERENCES mkt_competitor (id),
    category      text        NOT NULL CHECK (category IN ('feature', 'tariff', 'strategy', 'public_offer', 'market_fact',
                              'opportunity', 'recommendation')),
    kind          text        NOT NULL CHECK (kind IN ('confirmed_fact', 'assumption', 'recommendation')),
    origin        text        NOT NULL DEFAULT 'manual' CHECK (origin IN ('manual', 'ai')),
    direction     text        CHECK (direction IN ('home-services', 'beauty')),
    city          text        REFERENCES city (slug),
    title         text        NOT NULL CHECK (length(title) BETWEEN 1 AND 160),
    body          text        NOT NULL CHECK (length(body) BETWEEN 1 AND 2000),
    source_url    text        CHECK (source_url ~ '^https?://' AND length(source_url) <= 500),
    retrieved_on  date,
    archived_at   timestamptz,
    created_by    text        NOT NULL,
    created_at    timestamptz NOT NULL DEFAULT current_timestamp,
    updated_by    text        NOT NULL,
    updated_at    timestamptz NOT NULL DEFAULT current_timestamp,
    -- A fact always has its source and the date it was retrieved; AI output and opinions are never facts.
    CHECK (kind <> 'confirmed_fact' OR (source_url IS NOT NULL AND retrieved_on IS NOT NULL
           AND origin = 'manual' AND category NOT IN ('opportunity', 'recommendation')))
);
CREATE INDEX ix_mkt_market_observation_period ON mkt_market_observation (retrieved_on, created_at);
CREATE INDEX ix_mkt_market_observation_competitor ON mkt_market_observation (competitor_id);
