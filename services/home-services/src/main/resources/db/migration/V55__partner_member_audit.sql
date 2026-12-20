-- ADR 015 step 5: who changed membership of a business, visible to Control (read-only).
-- No phone numbers: invitations are referenced by id only.
CREATE TABLE partner_member_audit (
    id          bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    partner_id  uuid        NOT NULL REFERENCES partner (id),
    actor       text        NOT NULL CHECK (length(actor) BETWEEN 1 AND 128),
    action      text        NOT NULL CHECK (action IN ('ROLE_CHANGED', 'INVITE_CREATED', 'INVITE_REVOKED', 'INVITE_ACCEPTED')),
    target      text        NOT NULL CHECK (length(target) BETWEEN 1 AND 128),
    role        text        NOT NULL CHECK (role IN ('OWNER', 'MANAGER', 'STAFF', 'VIEWER')),
    occurred_at timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE INDEX partner_member_audit_partner_idx ON partner_member_audit (partner_id, id DESC);
