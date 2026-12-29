-- Synthetic, deterministic, personal-data-free rows. psql variable :scale multiplies the appointment volume.
INSERT INTO partner (id, name, city)
SELECT md5('be-partner-'||i)::uuid, 'Drill salon '||i, 'almaty' FROM generate_series(1, 40) i;
INSERT INTO specialist (id, partner_id, subject, name)
SELECT md5('be-spec-'||i)::uuid, md5('be-partner-'||(1 + i % 40))::uuid, 'drill-beauty-spec-'||i, 'Drill stylist '||i FROM generate_series(1, 160) i;
INSERT INTO service_offer (id, partner_id, category_id, city, title_ru, price_type, price_from_tenge, duration_minutes)
SELECT md5('be-offer-'||i)::uuid, md5('be-partner-'||(1 + i % 40))::uuid, (SELECT id FROM service_category ORDER BY id LIMIT 1),
       'almaty', 'Drill service '||i, 'fixed', 2000 + i, 60 FROM generate_series(1, 160) i;
INSERT INTO appointment_request (id, service_id, partner_id, specialist_id, consumer_subject, service_title_ru, partner_name, city,
                                 price_type, price_from_tenge, currency, duration_minutes, slot_start, slot_end, status, idempotency_key)
SELECT md5('be-appt-'||i)::uuid, o.id, o.partner_id, md5('be-spec-'||n)::uuid, 'drill-beauty-consumer-'||i, o.title_ru, 'Drill salon', 'almaty',
       'fixed', o.price_from_tenge, 'KZT', 60, timestamptz '2031-01-01 00:00+00' + i * interval '1 hour',
       timestamptz '2031-01-01 00:00+00' + i * interval '1 hour' + interval '1 hour',
       (ARRAY['pending','confirmed','completed','cancelled'])[1 + i % 4], 'drill-beauty-key-'||i
FROM generate_series(1, 4000 * :scale) i
CROSS JOIN LATERAL (SELECT 1 + i % 160 AS n) pick
JOIN service_offer o ON o.id = md5('be-offer-'||pick.n)::uuid;
INSERT INTO appointment_item (appointment_id, position, service_id, partner_id, title_ru, price_type, price_from_tenge, duration_minutes, buffer_minutes)
SELECT id, 0, service_id, partner_id, service_title_ru, price_type, price_from_tenge, duration_minutes, 0 FROM appointment_request;
INSERT INTO appointment_event (appointment_id, actor_role, actor_subject, action, to_status)
SELECT id, 'system', 'drill', 'create', status FROM appointment_request;
INSERT INTO review (id, appointment_id, consumer_subject, rating, comment)
SELECT md5('be-review-'||id::text)::uuid, id, consumer_subject, 4, 'synthetic' FROM appointment_request WHERE status = 'completed';
