-- Optional surname on the consumer profile (registration/profile-completion form).
-- Nullable: existing rows and clients that never send it keep working; clearing is not supported in this slice.
ALTER TABLE user_profile ADD COLUMN surname text CHECK (surname IS NULL OR char_length(btrim(surname)) BETWEEN 1 AND 60);
