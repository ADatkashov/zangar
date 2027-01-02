INSERT INTO feature_flag (flag_key, enabled, updated_by)
SELECT 'drill.flag_'||i, i % 3 = 0, 'drill' FROM generate_series(1, 200) i ON CONFLICT DO NOTHING;
INSERT INTO feature_flag_audit (id, flag_key, enabled, actor_subject)
SELECT md5('ff-audit-'||i)::uuid, 'drill.flag_'||(1 + i % 200), i % 2 = 0, 'drill' FROM generate_series(1, 1000 * :scale) i;
