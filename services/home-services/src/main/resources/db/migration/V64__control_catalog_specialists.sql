-- Control catalog editor (slots 054/055/060) and specialist onboarding (027/032). Expand-only.

-- Flags shown by the Control service form. Existing offers keep today's behaviour (online payment allowed, on-site visit).
ALTER TABLE service_offer
    ADD COLUMN online_payment boolean NOT NULL DEFAULT true,
    ADD COLUMN requires_visit boolean NOT NULL DEFAULT true;

-- Free-form service attributes (code -> short value). Rows are never deleted: active=false hides an attribute.
CREATE TABLE service_offer_attribute (
    offer_id   uuid        NOT NULL REFERENCES service_offer (id),
    code       text        NOT NULL CHECK (code ~ '^[a-z][a-z0-9_]{1,39}$'),
    value      text        NOT NULL CHECK (char_length(btrim(value)) BETWEEN 1 AND 200),
    sort_order integer     NOT NULL DEFAULT 0 CHECK (sort_order >= 0),
    active     boolean     NOT NULL DEFAULT true,
    updated_at timestamptz NOT NULL DEFAULT current_timestamp,
    PRIMARY KEY (offer_id, code)
);

-- A connection request exists for every specialist a business adds. Approval verifies the specialist (specialist.verified);
-- rejection restricts the account (specialist.restricted). Specialists that existed before this migration are recorded as
-- approved without an actor or decision date: no history is inferred.
CREATE TABLE specialist_connection_request (
    id            uuid PRIMARY KEY,
    specialist_id uuid        NOT NULL UNIQUE REFERENCES specialist (id),
    status        text        NOT NULL DEFAULT 'new' CHECK (status IN ('new', 'in_review', 'approved', 'rejected')),
    reason        text        CHECK (reason IS NULL OR char_length(btrim(reason)) BETWEEN 1 AND 500),
    decided_by    text        CHECK (decided_by IS NULL OR btrim(decided_by) <> ''),
    decided_at    timestamptz,
    created_at    timestamptz NOT NULL DEFAULT current_timestamp,
    CHECK (status IN ('approved', 'rejected') OR decided_at IS NULL)
);
CREATE INDEX specialist_connection_request_queue ON specialist_connection_request (status, created_at DESC);

INSERT INTO specialist_connection_request (id, specialist_id, status, created_at)
SELECT gen_random_uuid(), s.id, 'approved', s.created_at FROM specialist s;

CREATE FUNCTION specialist_open_connection_request() RETURNS trigger AS $$
BEGIN
    INSERT INTO specialist_connection_request (id, specialist_id, created_at)
    VALUES (gen_random_uuid(), NEW.id, NEW.created_at) ON CONFLICT (specialist_id) DO NOTHING;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER specialist_connection_request_open AFTER INSERT ON specialist
    FOR EACH ROW EXECUTE FUNCTION specialist_open_connection_request();
