-- Specialist invites: the salon hands a single-use, expiring code to the person; redeeming it with a signed-in
-- specialist token links that account. Only the SHA-256 of the code is stored.

CREATE TABLE specialist_invite (
    id                  uuid PRIMARY KEY,
    specialist_id       uuid        NOT NULL,
    partner_id          uuid        NOT NULL,
    code_hash           text        NOT NULL UNIQUE CHECK (code_hash ~ '^[a-f0-9]{64}$'),
    created_by_subject  text        NOT NULL CHECK (length(created_by_subject) BETWEEN 1 AND 128),
    created_at          timestamptz NOT NULL DEFAULT current_timestamp,
    expires_at          timestamptz NOT NULL,
    accepted_at         timestamptz,
    accepted_by_subject text        CHECK (accepted_by_subject IS NULL OR length(accepted_by_subject) <= 128),
    revoked_at          timestamptz,
    FOREIGN KEY (specialist_id, partner_id) REFERENCES specialist (id, partner_id),
    CHECK ((accepted_at IS NULL) = (accepted_by_subject IS NULL)),
    CHECK (accepted_at IS NULL OR revoked_at IS NULL)
);
CREATE UNIQUE INDEX uq_specialist_invite_open ON specialist_invite (specialist_id)
    WHERE accepted_at IS NULL AND revoked_at IS NULL;

-- Append-only history of a specialist's account and employment state.
CREATE TABLE specialist_account_event (
    id            bigserial PRIMARY KEY,
    specialist_id uuid        NOT NULL REFERENCES specialist (id),
    partner_id    uuid        NOT NULL REFERENCES partner (id),
    actor_role    text        NOT NULL CHECK (actor_role IN ('business', 'pro')),
    actor_subject text        NOT NULL CHECK (length(actor_subject) BETWEEN 1 AND 128),
    action        text        NOT NULL CHECK (action IN
        ('invited', 'invite_revoked', 'linked', 'unlinked', 'deactivated', 'activated')),
    invite_id     uuid,
    created_at    timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE INDEX idx_specialist_account_event ON specialist_account_event (specialist_id, id);

-- Refused redemptions per account: the rate limit and its audit trail. The code itself is never stored.
CREATE TABLE specialist_invite_failure (
    id         bigserial PRIMARY KEY,
    subject    text        NOT NULL CHECK (length(subject) BETWEEN 1 AND 128),
    created_at timestamptz NOT NULL
);
CREATE INDEX idx_specialist_invite_failure ON specialist_invite_failure (subject, created_at);
