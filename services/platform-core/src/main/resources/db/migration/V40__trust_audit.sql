-- Central security audit (ADR-025, decision 6): one append-only copy of the security events of every domain and shard.
-- Subjects are pseudonymous Identity ids; no name, phone, address, IP address, token or free text.

CREATE TABLE trust_audit_event (
    id              bigint      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_domain   text        NOT NULL,
    -- Empty on a domain with a single database.
    source_shard    text        NOT NULL CHECK (source_shard ~ '^[a-z0-9_-]{0,40}$'),
    -- The row of the domain's own journal: the same row sent again is the same record.
    source_event_id text        NOT NULL CHECK (length(source_event_id) BETWEEN 1 AND 200),
    type            text        NOT NULL CHECK (type ~ '^[a-z_]{1,40}$'),
    occurred_at     timestamptz NOT NULL,
    recorded_at     timestamptz NOT NULL DEFAULT clock_timestamp(),
    actor_subject   text        NOT NULL CHECK (length(actor_subject) BETWEEN 1 AND 128),
    actor_role      text        NOT NULL CHECK (actor_role IN ('consumer', 'business', 'pro', 'control', 'system', 'unknown')),
    action          text        NOT NULL CHECK (length(action) BETWEEN 1 AND 160),
    resource_type   text        CHECK (resource_type ~ '^[a-z_]{1,40}$'),
    resource_id     text        CHECK (length(resource_id) <= 128),
    city_id         uuid,
    correlation_id  text        CHECK (length(correlation_id) <= 64),
    result          text        NOT NULL CHECK (result IN ('SUCCESS', 'DENIED')),
    reason_code     text        CHECK (reason_code ~ '^[a-z0-9_]{1,64}$'),
    severity        text        NOT NULL CHECK (severity IN ('INFO', 'LOW', 'MEDIUM', 'HIGH')),
    UNIQUE (source_domain, source_shard, source_event_id)
);
CREATE INDEX trust_audit_time ON trust_audit_event (occurred_at DESC, id DESC);
CREATE INDEX trust_audit_actor ON trust_audit_event (actor_subject, occurred_at DESC);
CREATE INDEX trust_audit_resource ON trust_audit_event (resource_id) WHERE resource_id IS NOT NULL;
CREATE INDEX trust_audit_recorded ON trust_audit_event (recorded_at);

-- Erased accounts, by digest. Events of a subject can arrive after its erasure and are pseudonymised on arrival.
CREATE TABLE trust_erased_subject (
    subject_hash text        PRIMARY KEY CHECK (subject_hash ~ '^[0-9a-f]{64}$'),
    pseudonym    text        NOT NULL UNIQUE,
    erased_at    timestamptz NOT NULL DEFAULT clock_timestamp()
);

-- The only change of a record is the pseudonymisation of an erased subject. The only removal is retention, never of a
-- record younger than 30 days, whatever the configuration says.
CREATE FUNCTION trust_audit_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'UPDATE' THEN
        IF (to_jsonb(NEW) - 'actor_subject' - 'resource_id') = (to_jsonb(OLD) - 'actor_subject' - 'resource_id')
           AND (NEW.actor_subject = OLD.actor_subject OR NEW.actor_subject LIKE 'erased:%')
           AND (NEW.resource_id IS NOT DISTINCT FROM OLD.resource_id OR NEW.resource_id LIKE 'erased:%') THEN
            RETURN NEW;
        END IF;
    ELSIF TG_OP = 'DELETE' AND OLD.recorded_at < clock_timestamp() - interval '30 days' THEN
        RETURN OLD;
    END IF;
    RAISE EXCEPTION 'trust_audit_event is append-only';
END $$;
CREATE TRIGGER trust_audit_no_change BEFORE UPDATE OR DELETE ON trust_audit_event
    FOR EACH ROW EXECUTE FUNCTION trust_audit_guard();
CREATE TRIGGER trust_audit_no_truncate BEFORE TRUNCATE ON trust_audit_event
    FOR EACH STATEMENT EXECUTE FUNCTION trust_audit_guard();

CREATE FUNCTION trust_erasure_immutable() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'trust_erased_subject is append-only';
END $$;
CREATE TRIGGER trust_erased_no_change BEFORE UPDATE OR DELETE ON trust_erased_subject
    FOR EACH ROW EXECUTE FUNCTION trust_erasure_immutable();
CREATE TRIGGER trust_erased_no_truncate BEFORE TRUNCATE ON trust_erased_subject
    FOR EACH STATEMENT EXECUTE FUNCTION trust_erasure_immutable();
