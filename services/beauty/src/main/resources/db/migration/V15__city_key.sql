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

-- The single description of where each table's city comes from; triggers, backfill and report all read it.
-- ref_column: nullable reference to parent.id; when parent is NULL it is the table's own city slug column.
-- city_expr is evaluated on the parent row p. Order matters: a parent comes before its children.
CREATE FUNCTION city_key_sources()
RETURNS TABLE (ord integer, child text, ref_column text, parent text, city_expr text)
LANGUAGE sql IMMUTABLE AS $$
    VALUES
        (1, 'partner', 'city', NULL, NULL),
        (2, 'service_offer', 'city', NULL, NULL),
        (3, 'appointment_request', 'city', NULL, NULL),
        (4, 'partner_member', 'partner_id', 'partner', 'p.city_id'),
        (5, 'partner_schedule', 'partner_id', 'partner', 'p.city_id'),
        (6, 'specialist', 'partner_id', 'partner', 'p.city_id'),
        (7, 'specialist_account_event', 'partner_id', 'partner', 'p.city_id'),
        (8, 'specialist_invite', 'partner_id', 'partner', 'p.city_id'),
        (9, 'specialist_time_off', 'partner_id', 'partner', 'p.city_id'),
        (10, 'consumer_favorite_salon', 'partner_id', 'partner', 'p.city_id'),
        (11, 'pro_role_grant', 'specialist_id', 'specialist', 'p.city_id'),
        (12, 'service_offer_image', 'offer_id', 'service_offer', 'p.city_id'),
        (13, 'appointment_event', 'appointment_id', 'appointment_request', 'p.city_id'),
        (14, 'appointment_item', 'appointment_id', 'appointment_request', 'p.city_id'),
        (15, 'appointment_payment', 'appointment_id', 'appointment_request', 'p.city_id'),
        (16, 'appointment_payment_event', 'appointment_id', 'appointment_request', 'p.city_id'),
        (17, 'completion_confirmation', 'appointment_id', 'appointment_request', 'p.city_id'),
        (18, 'notification_outbox', 'appointment_id', 'appointment_request', 'p.city_id'),
        (19, 'review', 'appointment_id', 'appointment_request', 'p.city_id')
$$;

-- All locks up front, parents first, so writers cannot deadlock the migration half way.
LOCK TABLE partner, service_offer, appointment_request, partner_member, partner_schedule, specialist,
    specialist_account_event, specialist_invite, specialist_time_off, consumer_favorite_salon, pro_role_grant,
    service_offer_image, appointment_event, appointment_item, appointment_payment, appointment_payment_event,
    completion_confirmation, notification_outbox, review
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
