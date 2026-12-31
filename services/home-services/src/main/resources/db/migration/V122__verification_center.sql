-- Trust & Verification center: manual verification requests for companies and specialists, their private documents and an
-- append-only history. A request is a record of a human decision; no external check is performed or implied.

CREATE TABLE verification_request (
    id              uuid PRIMARY KEY,
    subject_type    text        NOT NULL CHECK (subject_type IN ('company', 'specialist')),
    subject_id      uuid        NOT NULL,
    subject_name    text        NOT NULL CHECK (length(subject_name) <= 200),
    partner_id      uuid        NOT NULL REFERENCES partner (id),
    type            text        NOT NULL,
    status          text        NOT NULL CHECK (status IN ('DRAFT', 'SUBMITTED', 'IN_REVIEW', 'APPROVED', 'REJECTED', 'REVOKED', 'EXPIRED', 'CANCELLED')),
    version         integer     NOT NULL DEFAULT 1,
    previous_id     uuid        REFERENCES verification_request (id),
    submitted_by    text        NOT NULL CHECK (length(submitted_by) BETWEEN 1 AND 128),
    provider        text        NOT NULL CHECK (provider ~ '^[a-z_]{1,40}$'),
    appealed        boolean     NOT NULL DEFAULT false,
    decision_reason text        CHECK (length(decision_reason) <= 500),
    expires_at      timestamptz,
    submitted_at    timestamptz,
    decided_at      timestamptz,
    created_at      timestamptz NOT NULL DEFAULT clock_timestamp(),
    updated_at      timestamptz NOT NULL DEFAULT clock_timestamp(),
    CHECK ((subject_type = 'company' AND type IN ('BUSINESS_REGISTRATION', 'LICENSE'))
        OR (subject_type = 'specialist' AND type IN ('IDENTITY', 'QUALIFICATION'))),
    CHECK (status NOT IN ('REJECTED', 'REVOKED') OR length(btrim(coalesce(decision_reason, ''))) > 0)
);
-- One open or valid request per subject and type; a resubmission follows a rejection, revocation or expiry.
CREATE UNIQUE INDEX verification_request_one_live ON verification_request (subject_type, subject_id, type)
    WHERE status IN ('DRAFT', 'SUBMITTED', 'IN_REVIEW', 'APPROVED');
CREATE INDEX verification_request_queue ON verification_request (status, submitted_at DESC, id);
CREATE INDEX verification_request_subject ON verification_request (subject_type, subject_id, created_at DESC);
CREATE INDEX verification_request_expiry ON verification_request (expires_at) WHERE status = 'APPROVED';

-- Private identity and company documents: only the storage key is kept here, the bytes stay in the private bucket.
CREATE TABLE verification_document (
    id           uuid PRIMARY KEY,
    request_id   uuid        NOT NULL REFERENCES verification_request (id),
    storage_key  text        NOT NULL UNIQUE,
    uploaded_by  text        NOT NULL CHECK (length(uploaded_by) BETWEEN 1 AND 128),
    content_type text        NOT NULL CHECK (content_type IN ('image/jpeg', 'image/png')),
    size_bytes   integer     NOT NULL CHECK (size_bytes BETWEEN 1 AND 10485760),
    confirmed_at timestamptz,
    created_at   timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX verification_document_request ON verification_document (request_id, created_at);

CREATE TABLE verification_event (
    id            bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    request_id    uuid        NOT NULL REFERENCES verification_request (id),
    action        text        NOT NULL CHECK (action IN ('CREATED', 'SUBMITTED', 'APPEALED', 'REVIEW_STARTED',
                                                          'APPROVED', 'REJECTED', 'REVOKED', 'EXPIRED', 'CANCELLED')),
    reason        text        CHECK (length(reason) <= 500),
    actor_subject text        NOT NULL,
    actor_role    text        NOT NULL CHECK (actor_role IN ('business', 'pro', 'control', 'system')),
    created_at    timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX verification_event_request ON verification_event (request_id, id);
-- Append-only, with one exception for account erasure: the free text may be cleared and the person replaced by 'erased'.
CREATE FUNCTION verification_event_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'UPDATE' THEN
        IF ROW(NEW.id, NEW.request_id, NEW.action, NEW.actor_role, NEW.created_at)
                IS NOT DISTINCT FROM ROW(OLD.id, OLD.request_id, OLD.action, OLD.actor_role, OLD.created_at)
                AND NEW.actor_subject IN (OLD.actor_subject, 'erased')
                AND (NEW.reason IS NULL OR NEW.reason IS NOT DISTINCT FROM OLD.reason) THEN
            RETURN NEW;
        END IF;
    END IF;
    RAISE EXCEPTION '% is append-only', TG_TABLE_NAME;
END $$;
CREATE TRIGGER verification_event_no_change BEFORE UPDATE OR DELETE ON verification_event
    FOR EACH ROW EXECUTE FUNCTION verification_event_guard();
CREATE TRIGGER verification_event_no_truncate BEFORE TRUNCATE ON verification_event
    FOR EACH STATEMENT EXECUTE FUNCTION security_history_immutable();

-- A decision reaches the person through the existing push outbox: company owners in Business, the specialist in Pro.
CREATE FUNCTION enqueue_verification_push() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    request verification_request%ROWTYPE;
BEGIN
    SELECT * INTO request FROM verification_request WHERE id = NEW.request_id;
    INSERT INTO notification_outbox(event_key, action, booking_id, target_id, device_id, subject, app)
    SELECT 'verification:' || NEW.id, 'verification_' || lower(NEW.action), NULL, request.id, d.id, d.subject, d.app
    FROM notification_device d
    LEFT JOIN notification_preference p ON p.subject = d.subject AND p.app = d.app
    WHERE coalesce(p.push_enabled, true) AND (
        (request.subject_type = 'company' AND d.app = 'business' AND EXISTS (SELECT FROM partner_member m
            WHERE m.partner_id = request.subject_id AND m.subject = d.subject AND m.role = 'OWNER'))
        OR (request.subject_type = 'specialist' AND d.app = 'pro' AND EXISTS (SELECT FROM specialist s
            WHERE s.id = request.subject_id AND s.active AND NOT s.restricted AND s.subject = d.subject))
    ) ON CONFLICT DO NOTHING;
    RETURN NEW;
END $$;
CREATE TRIGGER push_verification AFTER INSERT ON verification_event FOR EACH ROW
    WHEN (NEW.action IN ('APPROVED', 'REJECTED', 'REVOKED', 'EXPIRED'))
    EXECUTE FUNCTION enqueue_verification_push();

-- These tables are platform records, not city data. The existing catalog is extended, not rewritten, so that entries
-- added by other migrations are kept.
ALTER FUNCTION city_move_catalog() RENAME TO city_move_catalog_before_verification;
CREATE FUNCTION city_move_catalog()
RETURNS TABLE (table_name text, placement text, via_column text, via_table text, key_columns text)
LANGUAGE sql IMMUTABLE AS $$
    SELECT * FROM city_move_catalog_before_verification()
    UNION ALL
    VALUES ('verification_request', 'global', NULL::text, NULL::text, NULL::text),
           ('verification_document', 'global', NULL, NULL, NULL),
           ('verification_event', 'global', NULL, NULL, NULL)
$$;
