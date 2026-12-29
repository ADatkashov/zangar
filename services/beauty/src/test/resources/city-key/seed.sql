-- One row in every city-bound table, written exactly as the previous application release writes it (no city_id).
-- ${n} is the batch digit; ids are 0000000${n}-...-<two hex digits>.
INSERT INTO partner (id, name, city) VALUES ('0000000${n}-0000-0000-0000-000000000001', 'p${n}', 'almaty');
INSERT INTO partner_member (subject, partner_id) VALUES ('owner-${n}', '0000000${n}-0000-0000-0000-000000000001');
INSERT INTO service_offer (id, partner_id, city, title_ru, price_type, price_from_tenge, duration_minutes)
VALUES ('0000000${n}-0000-0000-0000-000000000002', '0000000${n}-0000-0000-0000-000000000001', 'almaty', 't', 'fixed', 1000, 60);
INSERT INTO specialist (id, partner_id, name) VALUES ('0000000${n}-0000-0000-0000-000000000003', '0000000${n}-0000-0000-0000-000000000001', 's');
INSERT INTO partner_schedule (partner_id, weekday, start_time, end_time) VALUES ('0000000${n}-0000-0000-0000-000000000001', 1, '09:00', '18:00');
INSERT INTO specialist_account_event (specialist_id, partner_id, actor_role, actor_subject, action)
VALUES ('0000000${n}-0000-0000-0000-000000000003', '0000000${n}-0000-0000-0000-000000000001', 'business', 'b', 'invited');
INSERT INTO specialist_invite (id, specialist_id, partner_id, code_hash, created_by_subject, expires_at)
VALUES (gen_random_uuid(), '0000000${n}-0000-0000-0000-000000000003', '0000000${n}-0000-0000-0000-000000000001', repeat('${n}', 64), 'b', now() + interval '1 day');
INSERT INTO specialist_time_off (id, specialist_id, partner_id, starts_at, ends_at)
VALUES (gen_random_uuid(), '0000000${n}-0000-0000-0000-000000000003', '0000000${n}-0000-0000-0000-000000000001', now() + interval '5 days', now() + interval '6 days');
INSERT INTO consumer_favorite_salon (consumer_subject, partner_id) VALUES ('client-${n}', '0000000${n}-0000-0000-0000-000000000001');
INSERT INTO pro_role_grant (subject, specialist_id, status, next_attempt_at, created_at)
VALUES ('pro-${n}', '0000000${n}-0000-0000-0000-000000000003', 'pending', now(), now());
INSERT INTO service_offer_image (id, offer_id, image_key, revision)
VALUES (gen_random_uuid(), '0000000${n}-0000-0000-0000-000000000002', 'img-${n}', '0123456789ab');
INSERT INTO notification_device (id, subject, app, installation_id, token, locale)
VALUES ('0000000${n}-0000-0000-0000-00000000000b', 'client-${n}', 'client', gen_random_uuid(), 'token-${n}-0123456789-0123456789', 'ru');
INSERT INTO appointment_request (id, service_id, partner_id, consumer_subject, service_title_ru, partner_name, city,
        price_type, price_from_tenge, currency, duration_minutes, slot_start, slot_end, status, idempotency_key)
VALUES ('0000000${n}-0000-0000-0000-000000000004', '0000000${n}-0000-0000-0000-000000000002', '0000000${n}-0000-0000-0000-000000000001',
        'client-${n}', 't', 'p', 'almaty', 'fixed', 1000, 'KZT', 60, now() + interval '1 day', now() + interval '25 hours', 'pending', 'idem-key-000${n}');
INSERT INTO appointment_event (appointment_id, actor_role, actor_subject, action, to_status)
VALUES ('0000000${n}-0000-0000-0000-000000000004', 'business', 'b', 'confirm', 'confirmed');
INSERT INTO appointment_item (appointment_id, position, service_id, partner_id, title_ru, price_type, price_from_tenge, duration_minutes, buffer_minutes)
VALUES ('0000000${n}-0000-0000-0000-000000000004', 0, '0000000${n}-0000-0000-0000-000000000002', '0000000${n}-0000-0000-0000-000000000001', 't', 'fixed', 1000, 60, 0);
INSERT INTO appointment_payment (appointment_id, method, status, amount_tenge) VALUES ('0000000${n}-0000-0000-0000-000000000004', 'cash', 'created', 1000);
INSERT INTO appointment_payment_event (appointment_id, actor_role, actor_subject, action, method, amount_tenge)
VALUES ('0000000${n}-0000-0000-0000-000000000004', 'consumer', 'client-${n}', 'method_selected', 'cash', 1000);
INSERT INTO completion_confirmation (appointment_id, consumer_subject) VALUES ('0000000${n}-0000-0000-0000-000000000004', 'client-${n}');
INSERT INTO notification_outbox (event_key, action, appointment_id, device_id, subject, app)
VALUES ('manual-${n}', 'confirm', '0000000${n}-0000-0000-0000-000000000004', '0000000${n}-0000-0000-0000-00000000000b', 'client-${n}', 'client');
INSERT INTO review (id, appointment_id, consumer_subject, rating)
VALUES (gen_random_uuid(), '0000000${n}-0000-0000-0000-000000000004', 'client-${n}', 5);
