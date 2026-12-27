-- ADR 015 step 4: phone-bound, single-use, time-limited invitations into a business.
-- No invitation code exists; possession of the verified phone number (Keycloak OTP) is the proof.
-- OWNER can never be granted by invitation (promote an existing member instead).
CREATE TABLE partner_member_invite (
    id          uuid PRIMARY KEY,
    partner_id  uuid        NOT NULL REFERENCES partner (id),
    phone       text        NOT NULL CHECK (phone ~ '^\+[1-9][0-9]{7,14}$'),
    role        text        NOT NULL CHECK (role IN ('MANAGER', 'STAFF', 'VIEWER')),
    invited_by  text        NOT NULL CHECK (length(invited_by) BETWEEN 1 AND 128),
    created_at  timestamptz NOT NULL DEFAULT current_timestamp,
    expires_at  timestamptz NOT NULL,
    accepted_by text,
    accepted_at timestamptz,
    revoked_at  timestamptz
);
CREATE UNIQUE INDEX partner_member_invite_pending_uq ON partner_member_invite (partner_id, phone)
    WHERE accepted_at IS NULL AND revoked_at IS NULL;
CREATE INDEX partner_member_invite_phone_idx ON partner_member_invite (phone)
    WHERE accepted_at IS NULL AND revoked_at IS NULL;

-- A member who joined through an invitation (not through their own onboarding application).
ALTER TABLE partner_member ADD COLUMN invite_id uuid REFERENCES partner_member_invite (id);
