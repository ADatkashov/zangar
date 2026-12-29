-- Synthetic, deterministic, personal-data-free data for load testing Beauty. Applied only to a disposable database built
-- from the real migrations. psql variables: :scale (volume multiplier).
-- Triggers and FK checks are off while seeding; CHECK, unique and exclusion constraints still apply.
SET session_replication_role = replica;
\set visits (200000 * :scale)
\set consumers (50000 * :scale)
CREATE SCHEMA load;
CREATE SEQUENCE load.race MINVALUE 0 START 0;

INSERT INTO partner (id, name, city, address_text)
SELECT md5('bt-partner-'||i)::uuid, 'Load salon '||i, CASE WHEN i % 5 < 3 THEN 'almaty' ELSE 'astana' END, 'Load street '||i
FROM generate_series(1, 200) i;

INSERT INTO partner_member (subject, partner_id)
SELECT 'bt-owner-'||i, md5('bt-partner-'||i)::uuid FROM generate_series(1, 200) i;

-- Five masters per salon: master n belongs to salon 1 + (n-1) % 200.
INSERT INTO specialist (id, partner_id, subject, name)
SELECT md5('bt-spec-'||i)::uuid, md5('bt-partner-'||(1 + (i-1) % 200))::uuid, 'bt-spec-'||i, 'Load master '||i
FROM generate_series(1, 1000) i;

INSERT INTO partner_schedule (partner_id, weekday, start_time, end_time)
SELECT md5('bt-partner-'||i)::uuid, d, '08:00', '22:00' FROM generate_series(1, 200) i, generate_series(1, 7) d;

-- Ten services per salon: service n belongs to salon 1 + (n-1) % 200.
INSERT INTO service_offer (id, partner_id, category_id, city, title_ru, title_en, description_ru, price_type, price_from_tenge,
                           duration_minutes)
SELECT md5('bt-offer-'||i)::uuid, p.id, c.ids[1 + i % array_length(c.ids, 1)], p.city,
       (ARRAY['Стрижка','Маникюр','Окрашивание','Массаж','Макияж'])[1 + i % 5]||' '||i, 'Load service '||i,
       'Синтетическая услуга для нагрузочного теста', CASE WHEN i % 2 = 0 THEN 'fixed' ELSE 'from' END, 3000 + (i % 100) * 100, 60
FROM generate_series(1, 2000) i
JOIN partner p ON p.id = md5('bt-partner-'||(1 + (i-1) % 200))::uuid,
     (SELECT array_agg(id ORDER BY id) AS ids FROM service_category WHERE active) c;

INSERT INTO service_offer_image (id, offer_id, image_key, revision)
SELECT md5('bt-img-'||i)::uuid, md5('bt-offer-'||i)::uuid, 'load/service-'||i, substr(md5(i::text), 1, 12)
FROM generate_series(1, 2000) i;

-- Every 8th visit is live. Live visits never overlap per master or per consumer (exclusion constraints).
-- Consumer 0 is the "heavy" one (every 100th visit, history only).
CREATE UNLOGGED TABLE load.a AS
SELECT i, live, k,
       CASE WHEN live THEN 1 + (k % 1000) ELSE 1 + (i % 1000) END AS spec_n,
       CASE WHEN live THEN 'bt-consumer-'||(1 + k % (:consumers - 1))
            WHEN i % 100 = 1 THEN 'bt-consumer-0' ELSE 'bt-consumer-'||(1 + i % (:consumers - 1)) END AS consumer,
       CASE WHEN live THEN (ARRAY['pending','confirmed','assigned','accepted'])[1 + k % 4]
            WHEN i % 10 < 8 THEN 'completed' ELSE 'cancelled' END AS status,
       CASE WHEN live THEN timestamptz '2027-01-01 03:00+00' + (k / 1000) * interval '1 day' + (k % 7) * interval '90 minutes'
            ELSE date_trunc('hour', current_timestamp - interval '365 days' + i * (interval '364 days' / :visits)) END AS slot_start,
       current_timestamp - interval '366 days' + i * (interval '365 days' / :visits) AS created_at
FROM (SELECT i, i % 8 = 0 AS live, i / 8 AS k FROM generate_series(1, :visits) i) s;

INSERT INTO appointment_request (id, service_id, partner_id, specialist_id, consumer_subject, service_title_ru, partner_name, city,
        price_type, price_from_tenge, currency, duration_minutes, slot_start, slot_end, status, idempotency_key, created_at, updated_at)
SELECT md5('bt-visit-'||a.i)::uuid, o.id, o.partner_id, md5('bt-spec-'||a.spec_n)::uuid, a.consumer, o.title_ru, p.name, p.city,
       o.price_type, o.price_from_tenge, 'KZT', 60, a.slot_start, a.slot_start + interval '60 minutes', a.status, 'seed-load-'||a.i,
       a.created_at, a.created_at
FROM load.a a
JOIN service_offer o ON o.id = md5('bt-offer-'||(1 + (a.spec_n - 1) % 200 + 200 * (a.i % 10)))::uuid
JOIN partner p ON p.id = o.partner_id;

INSERT INTO appointment_item (appointment_id, position, service_id, partner_id, title_ru, price_type, price_from_tenge,
                              duration_minutes, buffer_minutes)
SELECT id, 0, service_id, partner_id, service_title_ru, price_type, price_from_tenge, duration_minutes, 0 FROM appointment_request;

INSERT INTO appointment_event (appointment_id, actor_role, actor_subject, action, from_status, to_status, created_at)
SELECT md5('bt-visit-'||a.i)::uuid, e.role, 'load', e.action, e.f, e.t, a.created_at + e.n * interval '10 minutes'
FROM load.a a CROSS JOIN LATERAL (VALUES
        (0, 'consumer', 'create', NULL, 'pending', true),
        (1, 'business', 'assign', 'pending', 'assigned', a.status IN ('completed','assigned','accepted')),
        (2, 'pro', 'accept', 'assigned', 'accepted', a.status IN ('completed','accepted')),
        (3, 'pro', 'complete', 'accepted', 'completed', a.status = 'completed'),
        (1, 'consumer', 'cancel', 'pending', 'cancelled', a.status = 'cancelled'),
        (1, 'business', 'confirm', 'pending', 'confirmed', a.status = 'confirmed')
     ) e(n, role, action, f, t, present)
WHERE e.present;

INSERT INTO appointment_payment (appointment_id, method, status, amount_tenge, confirmed_at, confirmed_by_subject)
SELECT md5('bt-visit-'||i)::uuid, 'cash', 'succeeded', 5000, created_at, 'load' FROM load.a WHERE status = 'completed' AND i % 2 = 0;

INSERT INTO review (id, appointment_id, consumer_subject, rating, published, published_at)
SELECT md5('bt-review-'||i)::uuid, md5('bt-visit-'||i)::uuid, consumer, 3 + i % 3, true, created_at
FROM load.a WHERE status = 'completed' AND i % 5 < 2;

INSERT INTO notification_device (id, subject, app, installation_id, token, locale)
SELECT md5('bt-dev-b-'||i)::uuid, 'bt-owner-'||i, 'business', md5('bt-inst-b-'||i)::uuid, 'load-token-business-'||md5(i::text), 'ru'
FROM generate_series(1, 200) i;

DROP TABLE load.a;
RESET session_replication_role;
