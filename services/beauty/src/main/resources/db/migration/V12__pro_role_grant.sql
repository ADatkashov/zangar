-- Assignment of the Keycloak `pro` realm role after an invite code was redeemed. One row per account; a pending row
-- is retried until Keycloak accepts it. Created only by a fresh redemption.
CREATE TABLE pro_role_grant (
    subject         text PRIMARY KEY CHECK (length(subject) BETWEEN 1 AND 128),
    specialist_id   uuid        NOT NULL REFERENCES specialist (id),
    status          text        NOT NULL CHECK (status IN ('pending', 'granted', 'cancelled')),
    attempts        int         NOT NULL DEFAULT 0 CHECK (attempts >= 0),
    next_attempt_at timestamptz NOT NULL,
    created_at      timestamptz NOT NULL,
    granted_at      timestamptz,
    CHECK ((status = 'granted') = (granted_at IS NOT NULL))
);
CREATE INDEX idx_pro_role_grant_due ON pro_role_grant (next_attempt_at) WHERE status = 'pending';

ALTER TABLE specialist_account_event DROP CONSTRAINT specialist_account_event_action_check;
ALTER TABLE specialist_account_event ADD CONSTRAINT specialist_account_event_action_check CHECK (action IN
    ('invited', 'invite_revoked', 'linked', 'unlinked', 'deactivated', 'activated', 'role_grant_pending', 'role_granted'));
