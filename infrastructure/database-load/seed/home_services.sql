-- Synthetic, deterministic, personal-data-free data for load testing Home Services. Applied only to a disposable database
-- built from the real migrations. psql variables: :scale (volume multiplier).
-- Triggers and FK checks are off while seeding; CHECK, unique and exclusion constraints still apply.
SET session_replication_role = replica;
\set bookings (200000 * :scale)
\set consumers (50000 * :scale)
CREATE SCHEMA load;
CREATE SEQUENCE load.race MINVALUE 0 START 0;

INSERT INTO partner (id, name, city)
SELECT md5('hs-partner-'||i)::uuid, 'Load partner '||i,
       CASE WHEN i % 5 < 3 THEN 'almaty' ELSE (SELECT slug FROM city WHERE slug <> 'almaty' ORDER BY slug LIMIT 1) END
FROM generate_series(1, 500) i;

INSERT INTO partner_member (subject, partner_id)
SELECT 'hs-owner-'||i, md5('hs-partner-'||i)::uuid FROM generate_series(1, 500) i;

-- Five masters per partner: specialist n belongs to partner 1 + (n-1) % 500.
INSERT INTO specialist (id, partner_id, subject, name)
SELECT md5('hs-spec-'||i)::uuid, md5('hs-partner-'||(1 + (i-1) % 500))::uuid, 'hs-spec-'||i, 'Load master '||i
FROM generate_series(1, 2500) i;

INSERT INTO partner_schedule (partner_id, weekday, start_time, end_time)
SELECT md5('hs-partner-'||i)::uuid, d, '08:00', '22:00' FROM generate_series(1, 500) i, generate_series(1, 7) d;

-- Four offers per partner: offer n belongs to partner 1 + (n-1) % 500.
INSERT INTO service_offer (id, partner_id, city, title, summary, price_from, price_type, master_name, category_id, slot_minutes,
                           work_start, work_end, created_at, image_key)
SELECT md5('hs-offer-'||i)::uuid, p.id, p.city, (ARRAY['Уборка','Сантехник','Электрик','Ремонт','Мастер на час'])[1 + (i / 7) % 5]||' '||i,
       'Synthetic offer for load testing', 3000 + (i % 100) * 100, CASE WHEN i % 2 = 0 THEN 'fixed' ELSE 'from' END,
       'Load master '||i, c.ids[1 + i % array_length(c.ids, 1)], 60, '09:00', '20:00',
       timestamptz '2026-01-01' + i * interval '1 minute', 'load/offer-'||i
FROM generate_series(1, 2000) i
JOIN partner p ON p.id = md5('hs-partner-'||(1 + (i-1) % 500))::uuid,
     (SELECT array_agg(id ORDER BY id) AS ids FROM service_category WHERE active) c;

INSERT INTO service_offer_image (id, offer_id, image_key, revision, sort_order)
SELECT md5('hs-img-'||i)::uuid, md5('hs-offer-'||i)::uuid, 'load/offer-'||i||'-1', substr(md5(i::text), 1, 12), 0
FROM generate_series(1, 2000) i;

INSERT INTO user_profile (subject, display_name, surname)
SELECT 'hs-consumer-'||i, 'Client', 'Load' FROM generate_series(0, :consumers - 1) i;

-- Consumer 0 is the "heavy" one (every 100th order). Status mix: 70% completed, 12% cancelled, 5% declined, 13% live.
CREATE UNLOGGED TABLE load.b AS
SELECT i, 1 + i % 2000 AS offer_n,
       CASE WHEN i % 100 = 0 THEN 'hs-consumer-0' ELSE 'hs-consumer-'||(1 + i % (:consumers - 1)) END AS consumer,
       CASE WHEN h < 70 THEN 'completed' WHEN h < 82 THEN 'cancelled' WHEN h < 87 THEN 'declined' WHEN h < 90 THEN 'pending'
            WHEN h < 93 THEN 'confirmed' WHEN h < 96 THEN 'assigned' WHEN h < 98 THEN 'accepted' ELSE 'in_progress' END AS status,
       current_timestamp - interval '365 days' + i * (interval '365 days' / :bookings) AS created_at
FROM (SELECT i, (('x'||substr(md5('st-'||i), 1, 7))::bit(28)::int % 100) AS h FROM generate_series(1, :bookings) i) s;

INSERT INTO booking_request (id, offer_id, partner_id, consumer_subject, slot_start, slot_minutes, street, apartment, status,
                             idempotency_key, price_from, price_type, currency, specialist_id, created_at, updated_at, decision_deadline_at)
SELECT md5('hs-book-'||b.i)::uuid, o.id, o.partner_id, b.consumer,
       CASE WHEN b.status IN ('completed','cancelled','declined') THEN date_trunc('hour', b.created_at) + interval '1 day'
            ELSE timestamptz '2027-01-01 00:00+00' + b.i * interval '1 minute' END,
       60, 'Load street '||b.i, (1 + b.i % 90)::text, b.status, 'seed-'||b.i, o.price_from, o.price_type, 'KZT',
       CASE WHEN b.status IN ('completed','assigned','accepted','in_progress')
            THEN md5('hs-spec-'||(1 + (b.offer_n - 1) % 500 + 500 * (b.i % 5)))::uuid END,
       b.created_at, b.created_at,
       CASE WHEN b.status = 'pending' THEN timestamptz '2035-01-01' END
FROM load.b b JOIN service_offer o ON o.id = md5('hs-offer-'||b.offer_n)::uuid;

INSERT INTO booking_event (booking_id, actor_role, actor_subject, action, from_status, to_status, created_at)
SELECT md5('hs-book-'||b.i)::uuid, e.role, 'load', e.action, e.f, e.t, b.created_at + e.n * interval '10 minutes'
FROM load.b b CROSS JOIN LATERAL (VALUES
        (0, 'consumer', 'create', NULL, 'pending', true),
        (1, 'business', 'assign', 'pending', 'assigned', b.status IN ('completed','assigned','accepted','in_progress')),
        (2, 'pro', 'accept', 'assigned', 'accepted', b.status IN ('completed','accepted','in_progress')),
        (3, 'pro', 'start', 'accepted', 'in_progress', b.status IN ('completed','in_progress')),
        (4, 'pro', 'complete', 'in_progress', 'completed', b.status = 'completed'),
        (1, 'consumer', 'cancel', 'pending', 'cancelled', b.status = 'cancelled'),
        (1, 'business', 'decline', 'pending', 'declined', b.status = 'declined'),
        (1, 'business', 'confirm', 'pending', 'confirmed', b.status = 'confirmed')
     ) e(n, role, action, f, t, present)
WHERE e.present;

INSERT INTO review (id, booking_id, consumer_subject, rating, comment, published)
SELECT md5('hs-review-'||i)::uuid, md5('hs-book-'||i)::uuid, consumer, 3 + i % 3, 'synthetic', i % 5 <> 0
FROM load.b WHERE status = 'completed' AND i % 5 < 3;

INSERT INTO estimate (id, booking_id, kind, title, amount_tenge, status, proposed_by, created_at, decided_at)
SELECT md5('hs-est-'||i)::uuid, md5('hs-book-'||i)::uuid, 'extra', 'Materials', 1000 + i % 5000, 'approved',
       md5('hs-spec-1')::uuid, created_at, created_at
FROM load.b WHERE status = 'completed' AND i % 5 = 0;

INSERT INTO payment_intent (id, order_id, consumer_subject, provider, amount_tenge, commission_tenge, commission_bps,
                            pricing_model, settlement_partner_id, status, mode, method, confirmed_at, confirmed_by,
                            confirmed_by_role, created_at)
SELECT md5('hs-pay-'||b.i)::uuid, r.id, b.consumer, 'direct', r.price_from, 0, 0, 2, r.partner_id, 'succeeded', 'direct', 'cash',
       b.created_at, 'load', 'business', b.created_at
FROM load.b b JOIN booking_request r ON r.id = md5('hs-book-'||b.i)::uuid WHERE b.status = 'completed' AND b.i % 2 = 0;

INSERT INTO order_chat_message (id, client_message_id, seq, booking_id, specialist_id, author_role, author_subject, body)
SELECT md5('hs-msg-'||r.id||n)::uuid, md5('hs-cmsg-'||r.id||n)::uuid, row_number() OVER (), r.id, r.specialist_id,
       CASE WHEN n % 2 = 0 THEN 'consumer' ELSE 'specialist' END, 'load', 'synthetic message'
FROM (SELECT id, specialist_id FROM booking_request WHERE specialist_id IS NOT NULL ORDER BY id LIMIT 20000 * :scale) r,
     generate_series(1, 5) n;

INSERT INTO notification_device (id, subject, app, installation_id, token, locale)
SELECT md5('hs-dev-b-'||i)::uuid, 'hs-owner-'||i, 'business', md5('hs-inst-b-'||i)::uuid, 'load-token-business-'||md5(i::text), 'ru'
FROM generate_series(1, 500) i;

DROP TABLE load.b;
RESET session_replication_role;
