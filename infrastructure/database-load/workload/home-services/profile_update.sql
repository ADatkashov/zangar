-- ProfileRepository: a write to a person-level table (the ones a second shard keeps as a read copy).
\set c random(1, :consumers - 1)
BEGIN;
INSERT INTO user_profile(subject, display_name, surname) VALUES ('hs-consumer-' || :c, 'Load', 'Test')
ON CONFLICT (subject) DO UPDATE SET display_name = EXCLUDED.display_name, surname = EXCLUDED.surname, updated_at = current_timestamp;
COMMIT;
