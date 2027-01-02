-- ClientBookingService.create with double booking: every :burst consecutive attempts race for one (offer, slot).
SELECT nextval('load.race') / :burst AS m \gset
\set o 1
\set c random(1, :consumers - 1)
\set key random(1, 1000000000000000)
BEGIN;
SELECT b.id, b.status, b.offer_id, o.title, b.slot_start, b.slot_minutes, b.street, b.apartment, b.note, b.created_at, b.updated_at,
b.partner_id, b.consumer_subject, b.idempotency_key, b.version, b.specialist_id, sp.name AS specialist_name,
b.order_number, b.urgent, b.materials_needed, b.price_type, b.price_from, b.currency, b.latitude, b.longitude,
b.entrance, b.floor, b.address_comment, b.decision_deadline_at, b.cancel_reason_category,
up.display_name AS customer_display_name, up.surname AS customer_surname,
(SELECT count(*) FROM order_photo ph WHERE ph.booking_id = b.id AND ph.status = 'uploaded') AS photo_count,
(SELECT ev.created_at FROM booking_event ev WHERE ev.booking_id = b.id AND ev.to_status = 'in_progress' ORDER BY ev.id DESC LIMIT 1) AS started_at,
(SELECT ev.created_at FROM booking_event ev WHERE ev.booking_id = b.id AND ev.to_status = 'accepted' ORDER BY ev.id DESC LIMIT 1) AS accepted_at,
(SELECT ev.created_at FROM booking_event ev WHERE ev.booking_id = b.id AND ev.to_status = 'en_route' ORDER BY ev.id DESC LIMIT 1) AS en_route_at,
(SELECT ev.created_at FROM booking_event ev WHERE ev.booking_id = b.id AND ev.to_status = 'arrived' ORDER BY ev.id DESC LIMIT 1) AS arrived_at
FROM booking_request b JOIN service_offer o ON o.id = b.offer_id
LEFT JOIN specialist sp ON sp.id = b.specialist_id
LEFT JOIN user_profile up ON up.subject = b.consumer_subject
WHERE b.consumer_subject = 'hs-consumer-' || :c AND b.idempotency_key = 'lt-' || :key;
SELECT id, partner_id, slot_minutes, price_type, offer_price(id, price_type, price_from) AS price_from, currency
FROM service_offer WHERE active AND moderation_state = 'approved' AND id = md5('hs-offer-' || :o)::uuid \gset
SELECT weekday, start_time, end_time FROM partner_schedule WHERE partner_id = CAST(:partner_id AS uuid) ORDER BY weekday;
SELECT EXISTS (
  SELECT 1 FROM specialist s
  WHERE s.partner_id = CAST(:partner_id AS uuid) AND s.active AND s.available
  AND (NOT EXISTS (SELECT 1 FROM specialist_schedule ss0 WHERE ss0.specialist_id = s.id)
       OR EXISTS (SELECT 1 FROM specialist_schedule ss WHERE ss.specialist_id = s.id
                  AND ss.weekday = CAST(EXTRACT(ISODOW FROM ((timestamptz '2028-01-01 04:00+00' + CAST(:m AS integer) * interval '1 minute') AT TIME ZONE 'Asia/Almaty')) AS smallint)))
  AND NOT EXISTS (SELECT 1 FROM booking_request b2 WHERE b2.specialist_id = s.id
                  AND b2.status IN ('assigned','accepted','en_route','arrived','in_progress')
                  AND b2.slot_start < timestamptz '2028-01-01 05:00+00' + CAST(:m AS integer) * interval '1 minute'
                  AND timestamptz '2028-01-01 04:00+00' + CAST(:m AS integer) * interval '1 minute' < b2.slot_start + (b2.slot_minutes || ' minutes')::interval));
SELECT min_lead_minutes FROM control_order_policy WHERE id = 1;
SELECT decision_window_minutes FROM control_order_policy WHERE id = 1;
-- The application inserts plainly and classifies the unique violation; ON CONFLICT takes the same index wait without
-- aborting the pgbench client. A lost race rolls back, as in the application.
WITH ins AS (
  INSERT INTO booking_request(id, offer_id, partner_id, consumer_subject, slot_start, street, apartment, note, status, idempotency_key,
      urgent, materials_needed, price_type, price_from, currency, decision_deadline_at, slot_minutes)
  VALUES (md5('lt-' || :key)::uuid, CAST(:id AS uuid), CAST(:partner_id AS uuid), 'hs-consumer-' || :c,
      timestamptz '2028-01-01 04:00+00' + CAST(:m AS integer) * interval '1 minute', 'Load street', '1', NULL, 'pending', 'lt-' || :key,
      false, false, :price_type, CAST(:price_from AS integer), :currency, current_timestamp + interval '30 minutes', CAST(:slot_minutes AS integer))
  ON CONFLICT DO NOTHING RETURNING 1)
SELECT count(*) AS won FROM ins \gset
\if :won
INSERT INTO booking_event(booking_id, actor_role, actor_subject, action, from_status, to_status, detail)
VALUES (md5('lt-' || :key)::uuid, 'consumer', 'hs-consumer-' || :c, 'create', NULL, 'pending', NULL);
DELETE FROM order_draft WHERE owner_subject = 'hs-consumer-' || :c AND offer_id = CAST(:id AS uuid);
SELECT b.id, b.status, b.offer_id, o.title, b.slot_start, b.slot_minutes, b.street, b.apartment, b.note, b.created_at, b.updated_at,
b.partner_id, b.consumer_subject, b.idempotency_key, b.version, b.specialist_id, sp.name AS specialist_name,
b.order_number, b.urgent, b.materials_needed, b.price_type, b.price_from, b.currency, b.latitude, b.longitude,
b.entrance, b.floor, b.address_comment, b.decision_deadline_at, b.cancel_reason_category,
up.display_name AS customer_display_name, up.surname AS customer_surname,
(SELECT count(*) FROM order_photo ph WHERE ph.booking_id = b.id AND ph.status = 'uploaded') AS photo_count,
(SELECT ev.created_at FROM booking_event ev WHERE ev.booking_id = b.id AND ev.to_status = 'in_progress' ORDER BY ev.id DESC LIMIT 1) AS started_at,
(SELECT ev.created_at FROM booking_event ev WHERE ev.booking_id = b.id AND ev.to_status = 'accepted' ORDER BY ev.id DESC LIMIT 1) AS accepted_at,
(SELECT ev.created_at FROM booking_event ev WHERE ev.booking_id = b.id AND ev.to_status = 'en_route' ORDER BY ev.id DESC LIMIT 1) AS en_route_at,
(SELECT ev.created_at FROM booking_event ev WHERE ev.booking_id = b.id AND ev.to_status = 'arrived' ORDER BY ev.id DESC LIMIT 1) AS arrived_at
FROM booking_request b JOIN service_offer o ON o.id = b.offer_id
LEFT JOIN specialist sp ON sp.id = b.specialist_id
LEFT JOIN user_profile up ON up.subject = b.consumer_subject
WHERE b.id = md5('lt-' || :key)::uuid AND b.consumer_subject = 'hs-consumer-' || :c;
SELECT image_key FROM service_offer WHERE id = CAST(:id AS uuid) AND image_key IS NOT NULL;
COMMIT;
\else
ROLLBACK;
\endif
