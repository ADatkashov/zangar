-- One salon, one master: every :burst consecutive attempts race for one slot; all of them queue on the salon lock.
SELECT nextval('load.race') / :burst AS m \gset
\set pn 1
\set o 1
\set key random(1, 1000000000000000)
BEGIN;
SELECT a.id, a.appointment_number, a.status, a.service_id,
a.service_title_ru, a.service_title_kk, a.service_title_en,
a.partner_id, a.partner_name, a.city, a.specialist_id, sp.name AS specialist_name,
a.price_type, a.price_from_tenge, a.currency, a.duration_minutes, a.buffer_minutes,
a.slot_start, a.slot_end, a.version, a.created_at, a.updated_at, cc.confirmed_at AS completion_confirmed_at,
a.consumer_cancel_reason, pt.address_text, pt.latitude, pt.longitude,
pay.status AS payment_status, pay.method AS payment_method,
EXISTS (SELECT 1 FROM review r WHERE r.appointment_id = a.id) AS reviewed FROM appointment_request a
JOIN partner pt ON pt.id = a.partner_id
LEFT JOIN appointment_payment pay ON pay.appointment_id = a.id
LEFT JOIN specialist sp ON sp.id = a.specialist_id
LEFT JOIN completion_confirmation cc ON cc.appointment_id = a.id WHERE a.consumer_subject = 'bt-consumer-load-' || :key AND a.idempotency_key = 'lt-' || :key;
SELECT o.id, o.partner_id, p.name AS partner_name, o.city, p.timezone, o.title_ru, o.title_kk, o.title_en, o.price_type, o.price_from_tenge, o.currency, o.duration_minutes, o.buffer_minutes
FROM service_offer o JOIN partner p ON p.id = o.partner_id LEFT JOIN service_category c ON c.id = o.category_id
WHERE o.id = md5('bt-offer-' || :o)::uuid AND o.active AND p.active AND o.suspended_at IS NULL AND p.suspended_at IS NULL
  AND (o.category_id IS NULL OR c.active);
SELECT pg_advisory_xact_lock(hashtextextended('beauty.salon.' || md5('bt-partner-' || :pn)::uuid, 0));
SELECT a.id, a.appointment_number, a.status, a.service_id,
a.service_title_ru, a.service_title_kk, a.service_title_en,
a.partner_id, a.partner_name, a.city, a.specialist_id, sp.name AS specialist_name,
a.price_type, a.price_from_tenge, a.currency, a.duration_minutes, a.buffer_minutes,
a.slot_start, a.slot_end, a.version, a.created_at, a.updated_at, cc.confirmed_at AS completion_confirmed_at,
a.consumer_cancel_reason, pt.address_text, pt.latitude, pt.longitude,
pay.status AS payment_status, pay.method AS payment_method,
EXISTS (SELECT 1 FROM review r WHERE r.appointment_id = a.id) AS reviewed FROM appointment_request a
JOIN partner pt ON pt.id = a.partner_id
LEFT JOIN appointment_payment pay ON pay.appointment_id = a.id
LEFT JOIN specialist sp ON sp.id = a.specialist_id
LEFT JOIN completion_confirmation cc ON cc.appointment_id = a.id WHERE a.consumer_subject = 'bt-consumer-load-' || :key AND a.idempotency_key = 'lt-' || :key;
SELECT o.id, o.partner_id, p.name AS partner_name, o.city, p.timezone, o.title_ru, o.title_kk, o.title_en, o.price_type, o.price_from_tenge, o.currency, o.duration_minutes, o.buffer_minutes
FROM service_offer o JOIN partner p ON p.id = o.partner_id LEFT JOIN service_category c ON c.id = o.category_id
WHERE o.id = md5('bt-offer-' || :o)::uuid AND o.active AND p.active AND o.suspended_at IS NULL AND p.suspended_at IS NULL
  AND (o.category_id IS NULL OR c.active) \gset
SELECT start_time, end_time FROM partner_schedule WHERE partner_id = CAST(:partner_id AS uuid) AND weekday = 1;
SELECT id, name, active, available AND NOT restricted AS available FROM specialist WHERE id = md5('bt-spec-' || :pn)::uuid AND partner_id = CAST(:partner_id AS uuid);
SELECT partner_id, id FROM specialist WHERE partner_id = CAST(:partner_id AS uuid) AND active AND available AND NOT restricted ORDER BY name, id;
-- OccupancyRepository.visits (one day around the slot), folded into the busy/free decision Java makes on the rows.
SELECT count(*) FILTER (WHERE specialist_id = md5('bt-spec-' || :pn)::uuid AND slot_start < timestamptz '2028-01-03 05:00+00' + CAST(:m AS integer) * interval '1 hour' AND timestamptz '2028-01-03 04:00+00' + CAST(:m AS integer) * interval '1 hour' < slot_end) AS busy
FROM appointment_request
WHERE partner_id = CAST(:partner_id AS uuid) AND status IN ('pending','confirmed','assigned','accepted','in_progress')
  AND slot_start < timestamptz '2028-01-03 05:00+00' + CAST(:m AS integer) * interval '1 hour' + interval '1 day' AND timestamptz '2028-01-03 04:00+00' + CAST(:m AS integer) * interval '1 hour' - interval '1 day' < slot_end \gset
SELECT partner_id, specialist_id, starts_at, ends_at FROM specialist_time_off
WHERE partner_id = CAST(:partner_id AS uuid) AND starts_at < timestamptz '2028-01-03 05:00+00' + CAST(:m AS integer) * interval '1 hour' + interval '1 day' AND timestamptz '2028-01-03 04:00+00' + CAST(:m AS integer) * interval '1 hour' - interval '1 day' < ends_at;
\if :busy
ROLLBACK;
\else
INSERT INTO appointment_request (id, service_id, partner_id, specialist_id, consumer_subject, service_title_ru, service_title_kk,
    service_title_en, partner_name, city, price_type, price_from_tenge, currency, duration_minutes, buffer_minutes,
    slot_start, slot_end, status, idempotency_key, request_fingerprint)
VALUES (md5('lt-' || :key)::uuid, CAST(:id AS uuid), CAST(:partner_id AS uuid), md5('bt-spec-' || :pn)::uuid, 'bt-consumer-load-' || :key,
    :title_ru, NULL, NULL, :partner_name, :city, :price_type, CAST(:price_from_tenge AS integer), 'KZT', 60, 0,
    timestamptz '2028-01-03 04:00+00' + CAST(:m AS integer) * interval '1 hour', timestamptz '2028-01-03 05:00+00' + CAST(:m AS integer) * interval '1 hour', 'pending', 'lt-' || :key, 'load');
INSERT INTO appointment_item (appointment_id, position, service_id, partner_id, title_ru, price_type, price_from_tenge, duration_minutes, buffer_minutes)
VALUES (md5('lt-' || :key)::uuid, 0, CAST(:id AS uuid), CAST(:partner_id AS uuid), :title_ru, :price_type, CAST(:price_from_tenge AS integer), 60, 0);
INSERT INTO appointment_event (appointment_id, actor_role, actor_subject, action, from_status, to_status, detail)
VALUES (md5('lt-' || :key)::uuid, 'consumer', 'bt-consumer-load-' || :key, 'create', NULL, 'pending', NULL);
SELECT a.id, a.appointment_number, a.status, a.service_id,
a.service_title_ru, a.service_title_kk, a.service_title_en,
a.partner_id, a.partner_name, a.city, a.specialist_id, sp.name AS specialist_name,
a.price_type, a.price_from_tenge, a.currency, a.duration_minutes, a.buffer_minutes,
a.slot_start, a.slot_end, a.version, a.created_at, a.updated_at, cc.confirmed_at AS completion_confirmed_at,
a.consumer_cancel_reason, pt.address_text, pt.latitude, pt.longitude,
pay.status AS payment_status, pay.method AS payment_method,
EXISTS (SELECT 1 FROM review r WHERE r.appointment_id = a.id) AS reviewed FROM appointment_request a
JOIN partner pt ON pt.id = a.partner_id
LEFT JOIN appointment_payment pay ON pay.appointment_id = a.id
LEFT JOIN specialist sp ON sp.id = a.specialist_id
LEFT JOIN completion_confirmation cc ON cc.appointment_id = a.id WHERE a.id = md5('lt-' || :key)::uuid AND a.consumer_subject = 'bt-consumer-load-' || :key;
SELECT appointment_id, service_id, title_ru, title_kk, title_en, price_type, price_from_tenge, duration_minutes, buffer_minutes
FROM appointment_item WHERE appointment_id = md5('lt-' || :key)::uuid ORDER BY appointment_id, position;
COMMIT;
\endif
