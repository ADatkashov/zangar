-- PartnerBookingService list: expired-deadline probe, BookingRepository.partnerBookings (LIMIT 200), cancelledByOf.
-- The ids for cancelledByOf are fetched by an extra query (the application already has them in memory).
\set p random(1, 500)
BEGIN;
SELECT id FROM booking_request
WHERE status = 'pending' AND decision_deadline_at IS NOT NULL AND decision_deadline_at <= current_timestamp
  AND partner_id = md5('hs-partner-' || :p)::uuid ORDER BY decision_deadline_at, id LIMIT 100;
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
WHERE b.partner_id = md5('hs-partner-' || :p)::uuid AND (CAST(NULL AS text) IS NULL OR b.status = NULL)
ORDER BY b.urgent DESC, b.slot_start, b.id LIMIT 200;
SELECT array_agg(id) AS ids FROM (SELECT id FROM booking_request WHERE partner_id = md5('hs-partner-' || :p)::uuid ORDER BY urgent DESC, slot_start, id LIMIT 200) q \gset
SELECT booking_id, actor_role FROM booking_event WHERE booking_id = ANY(CAST(:ids AS uuid[])) AND to_status = 'cancelled' ORDER BY id DESC;
END;
