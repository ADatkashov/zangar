-- One row in every city-bound table, written exactly as the previous application release writes it (no city_id).
-- ${n} is the batch digit; ids are 0000000${n}-...-<two hex digits>.
INSERT INTO partner (id, name, city) VALUES ('0000000${n}-0000-0000-0000-000000000001', 'p${n}', 'almaty');
INSERT INTO service_offer (id, partner_id, city, title, summary, price_from, master_name)
VALUES ('0000000${n}-0000-0000-0000-000000000002', '0000000${n}-0000-0000-0000-000000000001', 'almaty', 't', 's', 1000, 'm');
INSERT INTO geo_district (id, city_slug, name_ru, name_kk, name_en)
VALUES ('0000000${n}-0000-0000-0000-00000000000a', 'almaty', 'd${n}', 'd${n}', 'd${n}');
INSERT INTO geo_zone (id, city_slug, name, polygon, area_km2)
VALUES ('0000000${n}-0000-0000-0000-000000000009', 'almaty', 'z${n}', '[[43.2,76.8],[43.3,76.8],[43.3,76.9]]', 1);
INSERT INTO geo_zone_district (zone_id, district_id) VALUES ('0000000${n}-0000-0000-0000-000000000009', '0000000${n}-0000-0000-0000-00000000000a');
INSERT INTO geo_zone_category (zone_id, category_id)
SELECT '0000000${n}-0000-0000-0000-000000000009', id FROM service_category LIMIT 1;
INSERT INTO service_offer_attribute (offer_id, code, value) VALUES ('0000000${n}-0000-0000-0000-000000000002', 'code', 'v');
INSERT INTO service_offer_image (id, offer_id, image_key, revision, sort_order)
VALUES (gen_random_uuid(), '0000000${n}-0000-0000-0000-000000000002', 'img-${n}', '0123456789ab', 0);
INSERT INTO offer_addon (id, offer_id, title, price, sort_order) VALUES (gen_random_uuid(), '0000000${n}-0000-0000-0000-000000000002', 'a', 1, 0);
INSERT INTO offer_work (id, offer_id, title_ru, sort_order) VALUES (gen_random_uuid(), '0000000${n}-0000-0000-0000-000000000002', 'w', 0);
INSERT INTO offer_view_daily (offer_id, day) VALUES ('0000000${n}-0000-0000-0000-000000000002', current_date);
INSERT INTO specialist (id, partner_id, name) VALUES ('0000000${n}-0000-0000-0000-000000000003', '0000000${n}-0000-0000-0000-000000000001', 's');
INSERT INTO offer_specialist (offer_id, specialist_id) VALUES ('0000000${n}-0000-0000-0000-000000000002', '0000000${n}-0000-0000-0000-000000000003');
INSERT INTO order_draft (owner_subject, offer_id, payload) VALUES ('client-${n}', '0000000${n}-0000-0000-0000-000000000002', '{}');
INSERT INTO home_collection (id, section) VALUES ('0000000${n}-0000-0000-0000-00000000000c', 'seasonal');
INSERT INTO home_collection_item (collection_id, offer_id, position) VALUES ('0000000${n}-0000-0000-0000-00000000000c', '0000000${n}-0000-0000-0000-000000000002', 1);
INSERT INTO home_special_offer (id, offer_id, percent, starts_at, ends_at, partner_agreement, created_by)
VALUES (gen_random_uuid(), '0000000${n}-0000-0000-0000-000000000002', 10, now(), now() + interval '1 day', 'agreed', 'op');
INSERT INTO user_favorite (subject, offer_id) VALUES ('client-${n}', '0000000${n}-0000-0000-0000-000000000002');
INSERT INTO user_service_view (subject, offer_id) VALUES ('client-${n}', '0000000${n}-0000-0000-0000-000000000002');
INSERT INTO specialist_schedule (specialist_id, weekday, start_time, end_time) VALUES ('0000000${n}-0000-0000-0000-000000000003', 1, '09:00', '18:00');
INSERT INTO specialist_document (id, specialist_id, kind) VALUES (gen_random_uuid(), '0000000${n}-0000-0000-0000-000000000003', 'identity');
INSERT INTO payment_collector (specialist_id, partner_id, granted_by) VALUES ('0000000${n}-0000-0000-0000-000000000003', '0000000${n}-0000-0000-0000-000000000001', 'b');
INSERT INTO user_favorite_master (subject, specialist_id) VALUES ('client-${n}', '0000000${n}-0000-0000-0000-000000000003');
INSERT INTO notification_device (id, subject, app, installation_id, token, locale)
VALUES ('0000000${n}-0000-0000-0000-00000000000b', 'client-${n}', 'client', gen_random_uuid(), 'token-${n}-0123456789-0123456789', 'ru');
INSERT INTO order_photo (id, owner_subject, content_type, size_bytes, storage_key)
VALUES ('0000000${n}-0000-0000-0000-000000000011', 'client-${n}', 'image/png', 1, 'op-a-${n}'),
       ('0000000${n}-0000-0000-0000-000000000012', 'client-${n}', 'image/png', 1, 'op-open-${n}');
INSERT INTO booking_request (id, offer_id, partner_id, consumer_subject, slot_start, street, apartment, status, idempotency_key, slot_minutes)
VALUES ('0000000${n}-0000-0000-0000-000000000004', '0000000${n}-0000-0000-0000-000000000002', '0000000${n}-0000-0000-0000-000000000001',
        'client-${n}', now() + interval '1 day', 'street', '1', 'pending', 'idem-key-${n}', 60);
UPDATE order_photo SET booking_id = '0000000${n}-0000-0000-0000-000000000004' WHERE id = '0000000${n}-0000-0000-0000-000000000011';
INSERT INTO booking_event (booking_id, actor_role, actor_subject, action, to_status)
VALUES ('0000000${n}-0000-0000-0000-000000000004', 'business', 'b', 'confirm', 'confirmed');
INSERT INTO notification_seen (subject, app, event_id)
SELECT 'client-${n}', 'client', id FROM booking_event WHERE booking_id = '0000000${n}-0000-0000-0000-000000000004' LIMIT 1;
INSERT INTO booking_photo (id, booking_id, kind, content_type, size_bytes, storage_key, uploaded_by)
VALUES (gen_random_uuid(), '0000000${n}-0000-0000-0000-000000000004', 'before', 'image/png', 1, 'bp-${n}', '0000000${n}-0000-0000-0000-000000000003');
INSERT INTO booking_call_session (id, booking_id, partner_id, initiated_by, provider, status, expires_at)
VALUES (gen_random_uuid(), '0000000${n}-0000-0000-0000-000000000004', '0000000${n}-0000-0000-0000-000000000001', 'consumer', 'mock', 'requested', now() + interval '1 hour');
INSERT INTO booking_control_note (id, booking_id, author_subject, body) VALUES (gen_random_uuid(), '0000000${n}-0000-0000-0000-000000000004', 'op', 'n');
INSERT INTO completion_confirmation (booking_id, consumer_subject) VALUES ('0000000${n}-0000-0000-0000-000000000004', 'client-${n}');
INSERT INTO control_order_action (actor_subject, idempotency_key, booking_id, action, request_hash, reason)
VALUES ('op', 'idem-action-${n}', '0000000${n}-0000-0000-0000-000000000004', 'cancel', repeat('a', 64), 'reason text');
INSERT INTO dispute (id, booking_id, consumer_subject, reason, description)
VALUES ('0000000${n}-0000-0000-0000-000000000005', '0000000${n}-0000-0000-0000-000000000004', 'client-${n}', 'other', 'd');
INSERT INTO control_dispute_decision (actor_subject, idempotency_key, dispute_id, request_hash, outcome)
VALUES ('op', gen_random_uuid(), '0000000${n}-0000-0000-0000-000000000005', repeat('a', 64), 'rejected');
INSERT INTO dispute_message (id, dispute_id, author_role, author_subject, body)
VALUES (gen_random_uuid(), '0000000${n}-0000-0000-0000-000000000005', 'consumer', 'client-${n}', 'hello');
INSERT INTO estimate (id, booking_id, kind, title, amount_tenge, proposed_by)
VALUES ('0000000${n}-0000-0000-0000-000000000006', '0000000${n}-0000-0000-0000-000000000004', 'estimate', 't', 100, '0000000${n}-0000-0000-0000-000000000003');
INSERT INTO estimate_line (id, estimate_id, position, kind, title, qty, unit_price_tenge, line_total_tenge)
VALUES (gen_random_uuid(), '0000000${n}-0000-0000-0000-000000000006', 1, 'service', 't', 1, 100, 100);
INSERT INTO order_chat_message (id, client_message_id, booking_id, specialist_id, author_role, author_subject, body)
VALUES (gen_random_uuid(), gen_random_uuid(), '0000000${n}-0000-0000-0000-000000000004', '0000000${n}-0000-0000-0000-000000000003', 'consumer', 'client-${n}', 'hi');
INSERT INTO order_chat_receipt (booking_id, subject, reader_role, delivered_seq, read_seq)
VALUES ('0000000${n}-0000-0000-0000-000000000004', 'client-${n}', 'consumer', 1, 1);
INSERT INTO order_stage (id, booking_id, position, title, created_by_role)
VALUES (gen_random_uuid(), '0000000${n}-0000-0000-0000-000000000004', 1, 't', 'pro');
INSERT INTO order_work_note (booking_id, comment, updated_role) VALUES ('0000000${n}-0000-0000-0000-000000000004', 'c', 'pro');
INSERT INTO specialist_location (booking_id, specialist_id, latitude, longitude)
VALUES ('0000000${n}-0000-0000-0000-000000000004', '0000000${n}-0000-0000-0000-000000000003', 43.2, 76.9);
INSERT INTO review (id, booking_id, consumer_subject, rating)
VALUES ('0000000${n}-0000-0000-0000-000000000007', '0000000${n}-0000-0000-0000-000000000004', 'client-${n}', 5);
INSERT INTO review_complaint (id, review_id, partner_id, reporter_subject, reason, priority)
VALUES (gen_random_uuid(), '0000000${n}-0000-0000-0000-000000000007', '0000000${n}-0000-0000-0000-000000000001', 'b', 'other', 'low');
INSERT INTO review_moderation_event (review_id, actor_subject, published) VALUES ('0000000${n}-0000-0000-0000-000000000007', 'op', true);
INSERT INTO review_photo (id, owner_subject, content_type, size_bytes, storage_key)
VALUES ('0000000${n}-0000-0000-0000-000000000013', 'client-${n}', 'image/png', 1, 'rp-${n}');
UPDATE review_photo SET review_id = '0000000${n}-0000-0000-0000-000000000007' WHERE id = '0000000${n}-0000-0000-0000-000000000013';
INSERT INTO review_reply (id, review_id, author_role, author_subject, body)
VALUES (gen_random_uuid(), '0000000${n}-0000-0000-0000-000000000007', 'business', 'b', 'thanks');
INSERT INTO payment_intent (id, order_id, consumer_subject, provider, amount_tenge, status)
VALUES ('0000000${n}-0000-0000-0000-000000000008', '0000000${n}-0000-0000-0000-000000000004', 'client-${n}', 'mock', 100, 'created');
INSERT INTO payment_event (id, intent_id, type) VALUES (gen_random_uuid(), '0000000${n}-0000-0000-0000-000000000008', 'created');
INSERT INTO payment_receipt (provider, operation_ref, intent_id, kind, amount_tenge)
VALUES ('mock', 'ref-${n}', '0000000${n}-0000-0000-0000-000000000008', 'transfer', 100);
INSERT INTO payment_return (id, intent_id, amount_tenge, reason, state, requested_by_role, requested_by)
VALUES (gen_random_uuid(), '0000000${n}-0000-0000-0000-000000000008', 1, 'r', 'requested', 'business', 'b');
INSERT INTO payment_settlement (id, intent_id, kind, amount_tenge, provider)
VALUES (gen_random_uuid(), '0000000${n}-0000-0000-0000-000000000008', 'platform_commission', 1, 'mock');
INSERT INTO notification_outbox (event_key, action, booking_id, device_id, subject, app)
VALUES ('manual-${n}', 'confirm', '0000000${n}-0000-0000-0000-000000000004', '0000000${n}-0000-0000-0000-00000000000b', 'client-${n}', 'client');
INSERT INTO realtime_event (topic, action, booking_id) VALUES ('order', 'manual', '0000000${n}-0000-0000-0000-000000000004');
