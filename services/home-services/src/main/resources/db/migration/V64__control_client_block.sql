-- ADR-017: service-side block of a client (consumer) subject, enforced on order creation. A row means "blocked";
-- unblocking deletes it (history lives in the append-only control_audit_log). No Keycloak admin plane involved.
CREATE TABLE control_client_block (
    subject    text PRIMARY KEY CHECK (btrim(subject) <> '' AND char_length(subject) <= 128),
    reason     text        NOT NULL CHECK (char_length(btrim(reason)) BETWEEN 1 AND 500),
    blocked_by text        NOT NULL CHECK (btrim(blocked_by) <> ''),
    blocked_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
