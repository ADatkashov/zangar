-- Synthetic, deterministic, personal-data-free rows. Lists only columns that are required today; later nullable/defaulted columns are fine.
-- psql variable :scale multiplies the order volume.
INSERT INTO partner (id, name, city)
SELECT md5('hs-partner-'||i)::uuid, 'Drill partner '||i, (SELECT slug FROM city ORDER BY slug LIMIT 1) FROM generate_series(1, 50) i;
INSERT INTO specialist (id, partner_id, subject, name)
SELECT md5('hs-spec-'||i)::uuid, md5('hs-partner-'||(1 + i % 50))::uuid, 'drill-spec-'||i, 'Drill specialist '||i FROM generate_series(1, 200) i;
INSERT INTO service_offer (id, partner_id, city, title, summary, price_from, master_name, category_id, work_start, work_end, slot_minutes)
SELECT md5('hs-offer-'||i)::uuid, md5('hs-partner-'||(1 + i % 50))::uuid, (SELECT slug FROM city ORDER BY slug LIMIT 1),
       'Drill offer '||i, 'Synthetic offer for the restore drill', 1000 + i, 'Drill master '||i,
       (SELECT id FROM service_category ORDER BY id LIMIT 1), '09:00', '18:00', 60 FROM generate_series(1, 200) i;
INSERT INTO booking_request (id, offer_id, partner_id, consumer_subject, slot_start, street, apartment, status, idempotency_key, price_from)
SELECT md5('hs-book-'||i)::uuid, md5('hs-offer-'||(1 + i % 200))::uuid, md5('hs-partner-'||(1 + (1 + i % 200) % 50))::uuid,
       'drill-consumer-'||(i % 997), timestamptz '2031-01-01 00:00+00' + i * interval '1 hour', 'Drill street '||i, (1 + i % 90)::text,
       (ARRAY['pending','confirmed','completed','cancelled'])[1 + i % 4], 'drill-key-'||i, 1000 + i % 500
FROM generate_series(1, 5000 * :scale) i;
INSERT INTO booking_event (booking_id, actor_role, actor_subject, action, to_status)
SELECT id, 'system', 'drill', 'create', status FROM booking_request;
INSERT INTO review (id, booking_id, consumer_subject, rating, comment)
SELECT md5('hs-review-'||id)::uuid, id, consumer_subject, 5, 'synthetic' FROM booking_request WHERE status = 'completed';
