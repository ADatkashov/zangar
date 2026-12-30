\set c random(1, :consumers - 1)
-- AppointmentReadRepository.consumerAppointments + items for a random customer (ids re-read by an extra query).
BEGIN READ ONLY;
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
LEFT JOIN completion_confirmation cc ON cc.appointment_id = a.id WHERE a.consumer_subject = 'bt-consumer-' || :c AND NOT coalesce(a.city_id = ANY(CAST('{}' AS uuid[])), false) AND (CAST(NULL AS text) IS NULL OR a.status = NULL)
ORDER BY a.slot_start DESC, a.id LIMIT 200;
SELECT array_agg(id) AS ids FROM (SELECT id FROM appointment_request WHERE consumer_subject = 'bt-consumer-' || :c ORDER BY slot_start DESC, id LIMIT 200) q \gset
SELECT appointment_id, service_id, title_ru, title_kk, title_en, price_type, price_from_tenge, duration_minutes, buffer_minutes
FROM appointment_item WHERE appointment_id = ANY(CAST(:ids AS uuid[])) ORDER BY appointment_id, position;
END;
