-- Stage 3 of ADR-024, expand step: an explicit city key (city_id) on every city-bound table. Nothing is removed,
-- renamed or made NOT NULL, and triggers fill the key, so the previous application version keeps working unchanged.
-- city_id is derived from the city slug alone (UUID v3 of 'zangar:city:<slug>', the same value as Java's
-- UUID.nameUUIDFromBytes), so every domain computes the same identifier without calling another service.
-- A city is never guessed: a row whose city cannot be derived keeps NULL and is listed by city_key_report().
--
-- Locks: one transaction; ACCESS EXCLUSIVE per altered table while columns are added and filled. lock_timeout aborts
-- instead of queueing traffic behind a long transaction: then just run it again.
SET LOCAL lock_timeout = '10s';

CREATE FUNCTION city_id_of(p_slug text) RETURNS uuid LANGUAGE sql IMMUTABLE STRICT PARALLEL SAFE AS $$
    SELECT (substr(h, 1, 12) || '3' || substr(h, 14, 3) || to_hex((('x' || substr(h, 17, 1))::bit(4)::integer & 3) | 8)
            || substr(h, 18))::uuid
    FROM (SELECT md5('zangar:city:' || p_slug) AS h) x
$$;

-- The city directory gets the same identifier (platform_db will adopt these values).
ALTER TABLE city ADD COLUMN id uuid GENERATED ALWAYS AS (city_id_of(slug)) STORED;
ALTER TABLE city ADD CONSTRAINT city_id_key UNIQUE (id);

-- The single description of where each table's city comes from; triggers, backfill and report all read it.
-- ref_column: nullable reference to parent.id; when parent is NULL it is the table's own city slug column.
-- city_expr is evaluated on the parent row p. Order matters: a parent comes before its children.
CREATE FUNCTION city_key_sources()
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

-- All locks up front, parents first, so writers cannot deadlock the migration half way.
LOCK TABLE geo_district, geo_zone, service_offer, geo_zone_district, geo_zone_category, service_offer_attribute,
    service_offer_image, offer_addon, offer_work, offer_view_daily, offer_specialist, order_draft,
    home_collection_item, home_special_offer, user_favorite, user_service_view, specialist, specialist_schedule,
    specialist_document, specialist_connection_request, payment_collector, user_favorite_master, booking_request,
    booking_event, booking_photo, booking_call_session, booking_control_note, completion_confirmation,
    control_order_action, dispute, estimate, order_chat_message, order_chat_receipt, order_photo, order_stage,
    order_work_note, review, specialist_location, notification_outbox, realtime_event, control_dispute_decision,
    dispute_message, estimate_line, notification_seen, review_complaint, review_moderation_event, review_photo,
    review_reply, payment_intent, payment_event, payment_receipt, payment_return, payment_settlement
    IN ACCESS EXCLUSIVE MODE;

CREATE FUNCTION city_key_fill() RETURNS trigger LANGUAGE plpgsql SET search_path = public, pg_temp AS $$
-- TG_ARGV: reference column, parent table ('' = own slug column), city expression over the parent row p.
DECLARE
    ref text := to_jsonb(NEW) ->> TG_ARGV[0];
    derived uuid;
BEGIN
    IF TG_OP = 'UPDATE' AND ref IS NOT DISTINCT FROM (to_jsonb(OLD) ->> TG_ARGV[0]) THEN
        RETURN NEW;
    END IF;
    IF TG_ARGV[1] = '' THEN
        NEW.city_id := city_id_of(ref);
        RETURN NEW;
    END IF;
    IF ref IS NOT NULL THEN
        EXECUTE format('SELECT %s FROM public.%I p WHERE p.id = ($1).%I', TG_ARGV[2], TG_ARGV[1], TG_ARGV[0])
            INTO derived USING NEW;
    END IF;
    -- An explicit value is kept only when the parent cannot tell the city (not attached yet, or parent unresolved).
    NEW.city_id := coalesce(derived, NEW.city_id);
    RETURN NEW;
END;
$$;

DO $$
DECLARE s record;
BEGIN
    FOR s IN SELECT * FROM city_key_sources() ORDER BY ord LOOP
        EXECUTE format('ALTER TABLE public.%I ADD COLUMN city_id uuid', s.child);
        EXECUTE format('CREATE TRIGGER city_key_fill BEFORE INSERT OR UPDATE OF %I ON public.%I '
                       'FOR EACH ROW EXECUTE FUNCTION city_key_fill(%L, %L, %L)',
                       s.ref_column, s.child, s.ref_column, coalesce(s.parent, ''), coalesce(s.city_expr, ''));
    END LOOP;
END;
$$;

-- Current-state rows follow their parent when it moves (a service re-assigned by Control, a partner changing city).
-- Orders and everything below them keep the city they were created in.
CREATE FUNCTION city_key_follow() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
-- TG_ARGV: pairs of (child table, reference column).
DECLARE
    target uuid := coalesce((to_jsonb(NEW) ->> 'city_id')::uuid, city_id_of(to_jsonb(NEW) ->> 'city'));
BEGIN
    FOR i IN 0 .. TG_NARGS / 2 - 1 LOOP
        EXECUTE format('UPDATE public.%I SET city_id = $1 WHERE %I = $2 AND city_id IS DISTINCT FROM $1',
                       TG_ARGV[2 * i], TG_ARGV[2 * i + 1]) USING target, NEW.id;
    END LOOP;
    RETURN NULL;
END;
$$;
REVOKE ALL ON FUNCTION city_key_follow() FROM PUBLIC;
CREATE TRIGGER city_key_follow AFTER UPDATE ON geo_zone FOR EACH ROW WHEN (OLD.city_id IS DISTINCT FROM NEW.city_id)
    EXECUTE FUNCTION city_key_follow('geo_zone_district', 'zone_id',
        'geo_zone_category', 'zone_id');
CREATE TRIGGER city_key_follow AFTER UPDATE ON service_offer FOR EACH ROW WHEN (OLD.city_id IS DISTINCT FROM NEW.city_id)
    EXECUTE FUNCTION city_key_follow('service_offer_attribute', 'offer_id',
        'service_offer_image', 'offer_id',
        'offer_addon', 'offer_id',
        'offer_work', 'offer_id',
        'offer_view_daily', 'offer_id',
        'offer_specialist', 'offer_id',
        'order_draft', 'offer_id',
        'home_collection_item', 'offer_id',
        'home_special_offer', 'offer_id',
        'user_favorite', 'offer_id',
        'user_service_view', 'offer_id');
CREATE TRIGGER city_key_follow AFTER UPDATE ON partner FOR EACH ROW WHEN (OLD.city IS DISTINCT FROM NEW.city)
    EXECUTE FUNCTION city_key_follow('specialist', 'partner_id');
CREATE TRIGGER city_key_follow AFTER UPDATE ON specialist FOR EACH ROW WHEN (OLD.city_id IS DISTINCT FROM NEW.city_id)
    EXECUTE FUNCTION city_key_follow('specialist_schedule', 'specialist_id',
        'specialist_document', 'specialist_id',
        'specialist_connection_request', 'specialist_id',
        'payment_collector', 'specialist_id',
        'user_favorite_master', 'specialist_id');

-- Verification: rows without a city. without_reference = no parent yet or by design; unresolved = has a parent but no
-- city could be derived; differs = the stored key is not what the parent says today (expected for history whose
-- parent moved). Run as the migration owner: SELECT * FROM city_key_report() WHERE without_city + differs > 0;
CREATE FUNCTION city_key_report()
RETURNS TABLE (table_name text, total bigint, without_city bigint, without_reference bigint, unresolved bigint,
               differs bigint)
LANGUAGE plpgsql SET search_path = public, pg_temp AS $$
DECLARE s record;
BEGIN
    FOR s IN SELECT * FROM city_key_sources() ORDER BY ord LOOP
        RETURN QUERY EXECUTE format(
            'SELECT %L::text, count(*), count(*) FILTER (WHERE c.city_id IS NULL), '
            'count(*) FILTER (WHERE c.city_id IS NULL AND c.%I IS NULL), '
            'count(*) FILTER (WHERE c.city_id IS NULL AND c.%I IS NOT NULL), '
            'count(*) FILTER (WHERE c.city_id <> %s) FROM public.%I c %s',
            s.child, s.ref_column, s.ref_column,
            CASE WHEN s.parent IS NULL THEN format('city_id_of(c.%I)', s.ref_column) ELSE s.city_expr END,
            s.child,
            CASE WHEN s.parent IS NULL THEN '' ELSE format('LEFT JOIN public.%I p ON p.id = c.%I', s.parent, s.ref_column) END);
    END LOOP;
END;
$$;

-- Fills every missing key that can be derived; idempotent, never overwrites. Existing triggers (append-only guards,
-- realtime, push) are switched off per table while it is filled, so a backfill emits no events. Owner only: rerun it
-- after an ambiguous parent was resolved by hand.
CREATE FUNCTION city_key_backfill() RETURNS bigint LANGUAGE plpgsql SET search_path = public, pg_temp AS $$
DECLARE
    s record;
    statement text;
    pending boolean;
    n bigint;
    filled bigint := 0;
BEGIN
    FOR s IN SELECT * FROM city_key_sources() ORDER BY ord LOOP
        IF s.parent IS NULL THEN
            statement := format('UPDATE public.%I c SET city_id = city_id_of(c.%I) WHERE c.city_id IS NULL AND c.%I IS NOT NULL',
                                s.child, s.ref_column, s.ref_column);
        ELSIF s.child = 'booking_request' THEN
            -- Control can change the city of a service, so today's city is not automatically the city of an old order.
            -- Evidence, in order: the order's map point must lie in that city's box; without a point (or a box) the
            -- service must not have been edited after the order was made. Otherwise the order stays unresolved.
            statement := $q$
                UPDATE booking_request b SET city_id = o.city_id
                FROM service_offer o LEFT JOIN city t ON t.slug = o.city
                WHERE o.id = b.offer_id AND b.city_id IS NULL AND CASE
                    WHEN b.latitude IS NOT NULL AND t.south IS NOT NULL
                        THEN b.latitude BETWEEN t.south AND t.north AND b.longitude BETWEEN t.west AND t.east
                    ELSE NOT EXISTS (SELECT 1 FROM control_configuration_event e WHERE e.resource_id = o.id::text
                        AND e.action = 'service.update' AND e.created_at > b.created_at)
                    END$q$;
        ELSE
            statement := format('UPDATE public.%I c SET city_id = %s FROM public.%I p '
                                'WHERE p.id = c.%I AND c.city_id IS NULL AND %s IS NOT NULL',
                                s.child, s.city_expr, s.parent, s.ref_column, s.city_expr);
        END IF;
        EXECUTE format('SELECT EXISTS (SELECT 1 FROM public.%I WHERE city_id IS NULL)', s.child) INTO pending;
        CONTINUE WHEN NOT pending;
        EXECUTE format('ALTER TABLE public.%I DISABLE TRIGGER USER', s.child);
        EXECUTE statement;
        GET DIAGNOSTICS n = ROW_COUNT;
        filled := filled + n;
        EXECUTE format('ALTER TABLE public.%I ENABLE TRIGGER USER', s.child);
    END LOOP;
    RETURN filled;
END;
$$;

REVOKE ALL ON FUNCTION city_key_report() FROM PUBLIC;
REVOKE ALL ON FUNCTION city_key_backfill() FROM PUBLIC;

SELECT city_key_backfill();

DO $$
DECLARE r record;
BEGIN
    FOR r IN SELECT * FROM city_key_report() WHERE unresolved > 0 LOOP
        RAISE WARNING 'city_id unresolved: % has % row(s)', r.table_name, r.unresolved;
    END LOOP;
END;
$$;
