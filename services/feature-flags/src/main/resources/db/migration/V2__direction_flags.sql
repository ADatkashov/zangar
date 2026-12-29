-- Direction switches (ADR-023 amendment): Home Services and Beauty launch together and each can be switched
-- off on its own from Control. Seeded on, like V1, so a migrated environment is usable without a manual toggle.
-- An existing row (toggled from Control before this migration ran) keeps its value.
INSERT INTO feature_flag (flag_key, enabled, updated_by)
VALUES ('beauty.enabled', true, 'system'),
       ('home_services.enabled', true, 'system')
ON CONFLICT (flag_key) DO NOTHING;
