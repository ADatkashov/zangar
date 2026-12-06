-- Display name of a signed-in user (platform capability "User Profile"). Expand-only; owner = token subject. Phone stays in Identity.
CREATE TABLE user_profile (
    subject       text PRIMARY KEY,
    display_name  text        NOT NULL CHECK (char_length(btrim(display_name)) BETWEEN 1 AND 60),
    updated_at    timestamptz NOT NULL DEFAULT current_timestamp
);
