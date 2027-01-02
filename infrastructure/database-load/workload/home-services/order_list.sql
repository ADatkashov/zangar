\set c random(1, :consumers - 1)
-- ClientOrderService.list: page (21), total, tab counts for a random customer (about 4 orders).
BEGIN READ ONLY;
SELECT b.id, b.order_number, b.status, b.offer_id,
CASE WHEN 'ru' = 'ru' THEN o.title ELSE coalesce(CASE WHEN 'ru' = 'kk' THEN o.title_kk ELSE o.title_en END, o.title) END AS title,
CASE WHEN 'ru' = 'kk' THEN c.title_kk WHEN 'ru' = 'en' THEN c.title_en ELSE c.title_ru END AS category,
coalesce((SELECT i.image_key FROM service_offer_image i WHERE i.offer_id = o.id AND i.available ORDER BY i.sort_order, i.id LIMIT 1), o.image_key) AS image_key,
b.slot_start, b.slot_minutes, b.street, b.apartment, b.price_type, b.price_from, b.currency,
(SELECT coalesce(sum(e.amount_tenge), 0) FROM estimate e WHERE e.booking_id = b.id AND e.status = 'approved') AS approved_total,
(SELECT count(*) FROM estimate e WHERE e.booking_id = b.id AND e.status = 'approved') AS approved_count,
b.created_at,
(SELECT max(ev.created_at) FROM booking_event ev WHERE ev.booking_id = b.id AND ev.action = 'complete' AND ev.to_status = 'completed') AS completed_at,
(SELECT ev.created_at FROM booking_event ev WHERE ev.booking_id = b.id AND ev.to_status IN ('cancelled', 'declined') ORDER BY ev.id DESC LIMIT 1) AS cancelled_at,
(SELECT ev.detail FROM booking_event ev WHERE ev.booking_id = b.id AND ev.action = 'cancel' AND ev.actor_role = 'consumer' AND ev.to_status = 'cancelled' ORDER BY ev.id DESC LIMIT 1) AS cancel_reason,
b.version, b.specialist_id, sp.name AS specialist_name, r.rating, r.published,
b.note, b.urgent, b.materials_needed, b.entrance, b.floor, b.address_comment, b.created_at AS sort_key,
b.decision_deadline_at,
EXISTS (SELECT 1 FROM booking_event ev WHERE ev.booking_id = b.id AND ev.action = 'auto_decline') AS auto_declined,
(SELECT pi.status FROM payment_intent pi WHERE pi.order_id = b.id AND pi.mode = 'direct'
ORDER BY (pi.confirmed_at IS NOT NULL OR pi.status = 'succeeded') DESC, pi.created_at DESC LIMIT 1) AS payment_state,
(SELECT count(*) FROM order_chat_message m WHERE m.booking_id = b.id AND m.author_role = 'specialist'
AND m.seq > coalesce((SELECT rc.read_seq FROM order_chat_receipt rc
WHERE rc.booking_id = b.id AND rc.subject = b.consumer_subject), 0)) AS unread_chat
FROM booking_request b
JOIN service_offer o ON o.id = b.offer_id
LEFT JOIN service_category c ON c.id = o.category_id
LEFT JOIN specialist sp ON sp.id = b.specialist_id
LEFT JOIN review r ON r.booking_id = b.id
WHERE b.consumer_subject = 'hs-consumer-' || :c AND b.status = 'completed' AND (CAST(NULL AS text) IS NULL OR lower(b.order_number) LIKE NULL)
ORDER BY b.created_at DESC, b.id DESC LIMIT 21;
SELECT count(*) FROM booking_request b JOIN service_offer o ON o.id = b.offer_id WHERE b.consumer_subject = 'hs-consumer-' || :c AND b.status = 'completed' AND (CAST(NULL AS text) IS NULL OR lower(b.order_number) LIKE NULL);
SELECT count(*) FILTER (WHERE status IN ('accepted','arrived','assigned','confirmed','en_route','in_progress','pending')), count(*) FILTER (WHERE status = 'completed'),
  count(*) FILTER (WHERE status IN ('cancelled','declined'))
FROM booking_request WHERE consumer_subject = 'hs-consumer-' || :c;
END;
