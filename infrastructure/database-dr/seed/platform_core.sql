INSERT INTO core.trust_audit_event (source_domain, source_shard, source_event_id, type, occurred_at, actor_subject,
                                    actor_role, action, result, severity)
SELECT CASE WHEN i % 2 = 0 THEN 'home' ELSE 'beauty' END, '', 'drill-'||i, 'drill', now() - make_interval(mins => i),
       'drill-subject-'||(i % 100), 'system', 'drill.action', 'SUCCESS', 'INFO'
FROM generate_series(1, 1000 * :scale) i ON CONFLICT DO NOTHING;
INSERT INTO core.trust_erased_subject (subject_hash, pseudonym)
SELECT md5('drill-'||i) || md5('erased-'||i), 'erased:drill-'||i FROM generate_series(1, 50) i ON CONFLICT DO NOTHING;
