-- Days a specialist does not work (vacation, holiday, sick day), as whole dates in the service time zone.
-- No reason is stored. A city child of specialist: keyed, moved and guarded like specialist_schedule. Expand-only.
CREATE TABLE specialist_time_off (
    id            uuid PRIMARY KEY,
    specialist_id uuid        NOT NULL REFERENCES specialist (id),
    starts_on     date        NOT NULL,
    ends_on       date        NOT NULL CHECK (ends_on >= starts_on),
    created_at    timestamptz NOT NULL DEFAULT current_timestamp,
    city_id       uuid
);
CREATE INDEX idx_specialist_time_off ON specialist_time_off (specialist_id, ends_on);

CREATE OR REPLACE FUNCTION city_key_sources()
RETURNS TABLE (ord integer, child text, ref_column text, parent text, city_expr text)
LANGUAGE sql IMMUTABLE AS $$
    VALUES
        (1, 'geo_district', 'city_slug', NULL, NULL),
        (2, 'geo_zone', 'city_slug', NULL, NULL),
        (3, 'service_offer', 'city', NULL, NULL),
        (4, 'geo_zone_district', 'zone_id', 'geo_zone', 'p.city_id'),
        (5, 'geo_zone_category', 'zone_id', 'geo_zone', 'p.city_id'),
        (6, 'service_offer_attribute', 'offer_id', 'service_offer', 'p.city_id'),
        (7, 'service_offer_image', 'offer_id', 'service_offer', 'p.city_id'),
        (8, 'offer_addon', 'offer_id', 'service_offer', 'p.city_id'),
        (9, 'offer_work', 'offer_id', 'service_offer', 'p.city_id'),
        (10, 'offer_view_daily', 'offer_id', 'service_offer', 'p.city_id'),
        (11, 'offer_specialist', 'offer_id', 'service_offer', 'p.city_id'),
        (12, 'order_draft', 'offer_id', 'service_offer', 'p.city_id'),
        (13, 'home_collection_item', 'offer_id', 'service_offer', 'p.city_id'),
        (14, 'home_special_offer', 'offer_id', 'service_offer', 'p.city_id'),
        (15, 'user_favorite', 'offer_id', 'service_offer', 'p.city_id'),
        (16, 'user_service_view', 'offer_id', 'service_offer', 'p.city_id'),
        (17, 'specialist', 'partner_id', 'partner', 'city_id_of(p.city)'),
        (18, 'specialist_schedule', 'specialist_id', 'specialist', 'p.city_id'),
        (54, 'specialist_time_off', 'specialist_id', 'specialist', 'p.city_id'),
        (19, 'specialist_document', 'specialist_id', 'specialist', 'p.city_id'),
        (20, 'specialist_connection_request', 'specialist_id', 'specialist', 'p.city_id'),
        (21, 'payment_collector', 'specialist_id', 'specialist', 'p.city_id'),
        (22, 'user_favorite_master', 'specialist_id', 'specialist', 'p.city_id'),
        (23, 'booking_request', 'offer_id', 'service_offer', 'p.city_id'),
        (24, 'booking_event', 'booking_id', 'booking_request', 'p.city_id'),
        (25, 'booking_photo', 'booking_id', 'booking_request', 'p.city_id'),
        (26, 'booking_call_session', 'booking_id', 'booking_request', 'p.city_id'),
        (27, 'booking_control_note', 'booking_id', 'booking_request', 'p.city_id'),
        (28, 'completion_confirmation', 'booking_id', 'booking_request', 'p.city_id'),
        (29, 'control_order_action', 'booking_id', 'booking_request', 'p.city_id'),
        (30, 'dispute', 'booking_id', 'booking_request', 'p.city_id'),
        (31, 'estimate', 'booking_id', 'booking_request', 'p.city_id'),
        (32, 'order_chat_message', 'booking_id', 'booking_request', 'p.city_id'),
        (33, 'order_chat_receipt', 'booking_id', 'booking_request', 'p.city_id'),
        (34, 'order_photo', 'booking_id', 'booking_request', 'p.city_id'),
        (35, 'order_stage', 'booking_id', 'booking_request', 'p.city_id'),
        (36, 'order_work_note', 'booking_id', 'booking_request', 'p.city_id'),
        (37, 'review', 'booking_id', 'booking_request', 'p.city_id'),
        (38, 'specialist_location', 'booking_id', 'booking_request', 'p.city_id'),
        (39, 'notification_outbox', 'booking_id', 'booking_request', 'p.city_id'),
        (40, 'realtime_event', 'booking_id', 'booking_request', 'p.city_id'),
        (41, 'control_dispute_decision', 'dispute_id', 'dispute', 'p.city_id'),
        (42, 'dispute_message', 'dispute_id', 'dispute', 'p.city_id'),
        (43, 'estimate_line', 'estimate_id', 'estimate', 'p.city_id'),
        (44, 'notification_seen', 'event_id', 'booking_event', 'p.city_id'),
        (45, 'review_complaint', 'review_id', 'review', 'p.city_id'),
        (46, 'review_moderation_event', 'review_id', 'review', 'p.city_id'),
        (47, 'review_photo', 'review_id', 'review', 'p.city_id'),
        (48, 'review_reply', 'review_id', 'review', 'p.city_id'),
        (49, 'payment_intent', 'order_id', 'booking_request', 'p.city_id'),
        (50, 'payment_event', 'intent_id', 'payment_intent', 'p.city_id'),
        (51, 'payment_receipt', 'intent_id', 'payment_intent', 'p.city_id'),
        (52, 'payment_return', 'intent_id', 'payment_intent', 'p.city_id'),
        (53, 'payment_settlement', 'intent_id', 'payment_intent', 'p.city_id')
$$;

CREATE TRIGGER city_key_fill BEFORE INSERT OR UPDATE OF specialist_id ON specialist_time_off
    FOR EACH ROW EXECUTE FUNCTION city_key_fill('specialist_id', 'specialist', 'p.city_id');

DROP TRIGGER city_key_follow ON specialist;
CREATE TRIGGER city_key_follow AFTER UPDATE ON specialist FOR EACH ROW WHEN (OLD.city_id IS DISTINCT FROM NEW.city_id)
    EXECUTE FUNCTION city_key_follow('specialist_schedule', 'specialist_id',
        'specialist_document', 'specialist_id',
        'specialist_connection_request', 'specialist_id',
        'payment_collector', 'specialist_id',
        'user_favorite_master', 'specialist_id',
        'specialist_time_off', 'specialist_id');

ALTER FUNCTION city_move_catalog() RENAME TO city_move_catalog_before_time_off;
CREATE FUNCTION city_move_catalog()
RETURNS TABLE (table_name text, placement text, via_column text, via_table text, key_columns text)
LANGUAGE sql IMMUTABLE AS $$
    SELECT * FROM public.city_move_catalog_before_time_off()
    UNION ALL
    VALUES ('specialist_time_off', 'city', NULL::text, NULL::text, NULL::text)
$$;

CREATE TRIGGER zz_city_move_guard BEFORE INSERT OR UPDATE OR DELETE ON specialist_time_off
    FOR EACH ROW EXECUTE FUNCTION city_move_guard();

-- As V102: created switched off, the city move switches them on.
CREATE POLICY zr_served ON specialist_time_off FOR SELECT USING (city_id IS NULL OR city_id <> ALL ((SELECT zr_cities_not_served())::uuid[]));
CREATE POLICY zr_insert ON specialist_time_off FOR INSERT WITH CHECK (true);
CREATE POLICY zr_update ON specialist_time_off FOR UPDATE USING (true) WITH CHECK (true);
CREATE POLICY zr_delete ON specialist_time_off FOR DELETE USING (true);
