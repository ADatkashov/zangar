-- Global identity (ADR-025): one subject for users and operators, domain roles kept per source. Personal data.
-- Everything here is a copy built from domain events; the domain databases stay the source of truth until a cutover.

-- What each domain last said about one of its records. Conflicts between domains are resolved on read, so the result
-- does not depend on the order of arrival. A removed marker is kept only for devices: an older registration of the same
-- installation from the other domain must not come back.
CREATE TABLE identity_record (
    source     text        NOT NULL,
    kind       text        NOT NULL CHECK (kind IN ('profile', 'address', 'operator', 'device', 'delivery_pref')),
    record_id  text        NOT NULL CHECK (length(record_id) <= 200),
    subject    text        CHECK (length(subject) BETWEEN 1 AND 128),
    payload    jsonb       NOT NULL,
    changed_at timestamptz NOT NULL,
    removed    boolean     NOT NULL DEFAULT false,
    updated_at timestamptz NOT NULL DEFAULT current_timestamp,
    PRIMARY KEY (source, kind, record_id),
    CHECK (removed OR subject IS NOT NULL),
    CHECK (NOT removed OR (kind = 'device' AND payload = '{}'::jsonb))
);
CREATE INDEX idx_identity_record_subject ON identity_record (subject);
CREATE INDEX idx_identity_record_id ON identity_record (kind, record_id);
CREATE INDEX idx_identity_record_token ON identity_record ((payload ->> 'token')) WHERE kind = 'device';

-- Append-only facts: marketing consent per audience and channel, notification preference per app and setting.
-- act_at is when the person acted; NULL when a row could not say, and such a permission never grants anything.
-- effective_at orders restrictions: for a restriction without a time it is when the domain reported it.
CREATE TABLE identity_choice (
    id           bigint      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source       text        NOT NULL,
    subject      text        NOT NULL CHECK (length(subject) BETWEEN 1 AND 128),
    kind         text        NOT NULL CHECK (kind IN ('consent', 'notification')),
    scope        text        NOT NULL,
    name         text        NOT NULL,
    allowed      boolean     NOT NULL,
    act_at       timestamptz,
    effective_at timestamptz NOT NULL,
    recorded_at  timestamptz NOT NULL DEFAULT current_timestamp,
    UNIQUE NULLS NOT DISTINCT (source, subject, kind, scope, name, allowed, act_at),
    CHECK (CASE kind
        WHEN 'consent' THEN scope IN ('CLIENT', 'PRO', 'BUSINESS') AND name IN ('push', 'sms', 'email')
        ELSE scope IN ('client', 'business', 'pro', 'control')
             AND name IN ('push', 'orders', 'reminders', 'support', 'details') END)
);
CREATE INDEX idx_identity_choice_subject ON identity_choice (subject);

-- Erased accounts, by digest only: a late or repeated event must not bring a person back.
CREATE TABLE identity_erasure (
    subject_hash text        PRIMARY KEY CHECK (length(subject_hash) = 64),
    requested_by text        NOT NULL,
    erased_at    timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE TABLE identity_erasure_ack (
    subject_hash text        NOT NULL REFERENCES identity_erasure ON DELETE CASCADE,
    domain       text        NOT NULL,
    acked_at     timestamptz NOT NULL DEFAULT current_timestamp,
    PRIMARY KEY (subject_hash, domain)
);

-- A deletion that was asked for but not executed: every required domain has to answer, and a role held elsewhere keeps
-- it open. The subject is kept only here and only until execution. waiting_for and blocked_by are the explicit state.
CREATE TABLE identity_erasure_request (
    subject_hash text        PRIMARY KEY CHECK (length(subject_hash) = 64),
    subject      text        NOT NULL CHECK (length(subject) BETWEEN 1 AND 128),
    requested_by text        NOT NULL,
    requested_at timestamptz NOT NULL DEFAULT current_timestamp,
    waiting_for  text        NOT NULL DEFAULT '',
    blocked_by   text        NOT NULL DEFAULT ''
);
-- erased: the domain has purged the person itself; cleared: it has nothing against it; blocked: it refuses for now.
CREATE TABLE identity_erasure_answer (
    subject_hash text        NOT NULL REFERENCES identity_erasure_request ON DELETE CASCADE,
    domain       text        NOT NULL,
    answer       text        NOT NULL CHECK (answer IN ('erased', 'cleared', 'blocked')),
    reason       text        CHECK (length(reason) <= 40),
    answered_at  timestamptz NOT NULL,
    PRIMARY KEY (subject_hash, domain)
);

-- Consent history of erased accounts, pseudonymised: proof of who agreed to what and when. Removed only by retention.
CREATE TABLE identity_consent_evidence (
    id           bigint      PRIMARY KEY,
    subject_hash text        NOT NULL REFERENCES identity_erasure,
    source       text        NOT NULL,
    audience     text        NOT NULL,
    channel      text        NOT NULL,
    granted      boolean     NOT NULL,
    act_at       timestamptz,
    recorded_at  timestamptz NOT NULL,
    archived_at  timestamptz NOT NULL DEFAULT current_timestamp
);

CREATE FUNCTION identity_subject_hash(subject text) RETURNS text LANGUAGE sql IMMUTABLE
    AS $$ SELECT pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(subject, 'UTF8')), 'hex') $$;

CREATE FUNCTION identity_append_only() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION '% is append-only', TG_TABLE_NAME USING ERRCODE = '23000';
END $$;
CREATE TRIGGER identity_choice_no_update BEFORE UPDATE ON identity_choice
    FOR EACH ROW EXECUTE FUNCTION identity_append_only();
CREATE TRIGGER identity_evidence_no_update BEFORE UPDATE ON identity_consent_evidence
    FOR EACH ROW EXECUTE FUNCTION identity_append_only();

-- A fact leaves only with its person.
CREATE FUNCTION identity_choice_erased_only() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM core.identity_erasure WHERE subject_hash = core.identity_subject_hash(OLD.subject))
    THEN
        RAISE EXCEPTION 'identity_choice is append-only' USING ERRCODE = '23000';
    END IF;
    RETURN OLD;
END $$;
CREATE TRIGGER identity_choice_no_delete BEFORE DELETE ON identity_choice
    FOR EACH ROW EXECUTE FUNCTION identity_choice_erased_only();

-- The stage 5 staging copy (public.global_entity_copy, GLOBAL_COPY.md) belongs to the migration owner and the runtime
-- role has no privilege on it. These two functions are its only reach into it: delete, never read.
CREATE FUNCTION identity_copy_erase() RETURNS integer LANGUAGE plpgsql SECURITY DEFINER
    SET search_path = pg_catalog, pg_temp AS $$
DECLARE removed integer;
BEGIN
    IF to_regclass('public.global_entity_copy') IS NULL THEN
        RETURN 0;
    END IF;
    DELETE FROM public.global_entity_copy
        WHERE core.identity_subject_hash(doc ->> 'subject') IN (SELECT subject_hash FROM core.identity_erasure)
           OR core.identity_subject_hash(doc ->> 'owner_subject') IN (SELECT subject_hash FROM core.identity_erasure);
    GET DIAGNOSTICS removed = ROW_COUNT;
    RETURN removed;
END $$;

-- Retention of copied personal rows. Reference tables (catalogue data) stay. At least one day, so that a mistaken
-- argument cannot empty a copy that is being verified.
CREATE FUNCTION identity_copy_expire(max_age interval) RETURNS integer LANGUAGE plpgsql SECURITY DEFINER
    SET search_path = pg_catalog, pg_temp AS $$
DECLARE removed integer;
BEGIN
    IF max_age < interval '1 day' THEN
        RAISE EXCEPTION 'copy retention must be at least one day';
    END IF;
    IF to_regclass('public.global_entity_copy') IS NULL THEN
        RETURN 0;
    END IF;
    DELETE FROM public.global_entity_copy
        WHERE table_name NOT IN ('city', 'vertical', 'vertical_city', 'platform_maintenance')
          AND copied_at < current_timestamp - max_age;
    GET DIAGNOSTICS removed = ROW_COUNT;
    RETURN removed;
END $$;

REVOKE ALL ON FUNCTION identity_copy_erase(), identity_copy_expire(interval) FROM PUBLIC;
