-- Saved addresses of a signed-in user (platform capability "Addresses"; kept in this service's database until a separate owner is approved).
-- Expand-only. Owned by the token subject; the client generates the id so a retry is idempotent. Real deletion is allowed (personal data).
CREATE TABLE user_address (
    id             uuid PRIMARY KEY,
    owner_subject  text        NOT NULL,
    label          text        NOT NULL DEFAULT '' CHECK (char_length(label) <= 40),
    street         text        NOT NULL CHECK (char_length(btrim(street)) BETWEEN 1 AND 200),
    apartment      text        NOT NULL DEFAULT '' CHECK (char_length(apartment) <= 20),
    created_at     timestamptz NOT NULL DEFAULT current_timestamp,
    updated_at     timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE INDEX ix_user_address_owner ON user_address (owner_subject, created_at);
