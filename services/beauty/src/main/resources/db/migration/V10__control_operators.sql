-- ADR-016 in Beauty's own database: fine-grained Control operator roles (keyed by Keycloak subject) and an append-only
-- audit log of Control writes. The realm role `control` stays the gate; this table only NARROWS what an operator may do.
-- No row is seeded: the first super admin comes from deployment configuration, never from data in Git.
CREATE TABLE control_operator (
    subject        text PRIMARY KEY CHECK (btrim(subject) <> '' AND char_length(subject) <= 128),
    display_name   text        NOT NULL CHECK (char_length(btrim(display_name)) BETWEEN 1 AND 80),
    role           text        NOT NULL CHECK (role IN ('super_admin', 'support', 'finance', 'catalog', 'analyst')),
    active         boolean     NOT NULL DEFAULT true,
    invited_by     text        NOT NULL CHECK (btrim(invited_by) <> ''),
    created_at     timestamptz NOT NULL DEFAULT clock_timestamp(),
    updated_at     timestamptz NOT NULL DEFAULT clock_timestamp(),
    deactivated_at timestamptz,
    CHECK (active = (deactivated_at IS NULL))
);
CREATE INDEX control_operator_role_active ON control_operator (role) WHERE active;

-- before/after hold only the changed non-personal flags; no IP addresses, tokens, request bodies or contacts.
CREATE TABLE control_audit_log (
    id            bigserial PRIMARY KEY,
    actor_subject text        NOT NULL CHECK (btrim(actor_subject) <> ''),
    actor_role    text        NOT NULL,
    action        text        NOT NULL CHECK (action ~ '^[a-z]+\.[a-z_]+$'),
    target_type   text        NOT NULL CHECK (target_type IN ('operator', 'partner', 'specialist', 'service', 'review')),
    target_id     text        NOT NULL CHECK (btrim(target_id) <> ''),
    before_state  jsonb,
    after_state   jsonb,
    reason        text        CHECK (char_length(reason) <= 500),
    created_at    timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX control_audit_log_created ON control_audit_log (created_at DESC, id DESC);
CREATE INDEX control_audit_log_actor ON control_audit_log (actor_subject, id DESC);
CREATE INDEX control_audit_log_target ON control_audit_log (target_type, target_id, id DESC);
CREATE INDEX control_audit_log_action ON control_audit_log (action, id DESC);

CREATE FUNCTION control_audit_log_immutable() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'control_audit_log is append-only';
END;
$$;
CREATE TRIGGER control_audit_log_no_change BEFORE UPDATE OR DELETE ON control_audit_log
    FOR EACH ROW EXECUTE FUNCTION control_audit_log_immutable();
CREATE TRIGGER control_audit_log_no_truncate BEFORE TRUNCATE ON control_audit_log
    FOR EACH STATEMENT EXECUTE FUNCTION control_audit_log_immutable();
