-- Stage 7 of ADR-024: what a city move between shards needs from this schema (docs/database/CITY_MOVE_RUNBOOK.md).
-- Adds functions and triggers only: no table, column or row changes. In a database that is not a shard (no
-- route_fence) every check passes, so the running application behaves as before.
SET LOCAL lock_timeout = '10s';

-- Every table is classified; a move refuses a schema with a table missing from this list.
-- city: moves with its city_id (via_table/via_column: the city comes from that parent). reference: copied to the other
-- shard, never owned by a city. global: stays where it is. local: per-shard infrastructure.
CREATE FUNCTION city_move_catalog()
RETURNS TABLE (table_name text, placement text, via_column text, via_table text, key_columns text)
LANGUAGE sql IMMUTABLE AS $$
    VALUES
        ('service_category', 'reference', NULL::text, NULL::text, NULL::text),
        ('partner', 'city', NULL, NULL, NULL),
        ('service_offer', 'city', NULL, NULL, NULL),
        ('appointment_request', 'city', NULL, NULL, NULL),
        ('partner_member', 'city', NULL, NULL, NULL),
        ('partner_schedule', 'city', NULL, NULL, NULL),
        ('specialist', 'city', NULL, NULL, NULL),
        ('specialist_account_event', 'city', NULL, NULL, NULL),
        ('specialist_invite', 'city', NULL, NULL, NULL),
        ('specialist_time_off', 'city', NULL, NULL, NULL),
        ('specialist_schedule', 'city', NULL, NULL, NULL),
        ('specialist_break', 'city', NULL, NULL, NULL),
        ('consumer_favorite_salon', 'city', NULL, NULL, NULL),
        ('pro_role_grant', 'city', NULL, NULL, NULL),
        ('service_offer_image', 'city', NULL, NULL, NULL),
        ('appointment_event', 'city', NULL, NULL, NULL),
        ('appointment_item', 'city', NULL, NULL, NULL),
        ('appointment_payment', 'city', NULL, NULL, NULL),
        ('appointment_payment_event', 'city', NULL, NULL, NULL),
        ('completion_confirmation', 'city', NULL, NULL, NULL),
        ('notification_outbox', 'city', NULL, NULL, NULL),
        ('review', 'city', NULL, NULL, NULL),
        ('event_inbox', 'city', NULL, NULL, NULL),
        ('control_audit_log', 'global', NULL, NULL, NULL),
        ('control_operator', 'global', NULL, NULL, NULL),
        ('notification_device', 'global', NULL, NULL, NULL),
        ('notification_preference', 'global', NULL, NULL, NULL),
        ('service_metadata', 'global', NULL, NULL, NULL),
        ('specialist_invite_failure', 'global', NULL, NULL, NULL),
        ('user_notification_state', 'global', NULL, NULL, NULL),
        ('event_outbox', 'local', NULL, NULL, NULL),
        ('route_fence', 'local', NULL, NULL, NULL),
        ('zr_database_identity', 'local', NULL, NULL, NULL)
$$;

-- References without a foreign key whose target must travel along.
CREATE FUNCTION city_move_soft_references()
RETURNS TABLE (child text, child_columns text, parent text, parent_columns text)
LANGUAGE sql IMMUTABLE AS $$
    VALUES
        ('notification_outbox', '{device_id}', 'notification_device', '{id}'),
        ('notification_outbox', '{subject,app}', 'notification_preference', '{subject,app}')
$$;

-- True when this database is a shard that does not currently accept writes for the city.
-- Background jobs filter on it, so rows of a moving or moved city never stop the work for other cities.
CREATE FUNCTION city_open(p_city uuid) RETURNS boolean
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
BEGIN
    IF p_city IS NULL OR to_regclass('public.route_fence') IS NULL THEN
        RETURN true;
    END IF;
    RETURN NOT EXISTS (SELECT 1 FROM public.route_fence
                       WHERE domain_code = 'beauty' AND city_id = p_city AND state <> 'OPEN');
END $$;

-- The write fence on the data itself: whatever a router or a cache believes, a shard that fenced or gave away a city
-- rejects every write of its rows (SQLSTATE ZR001). The advisory lock is the one a fence change takes, so the change
-- waits for writers in flight and later writers see the new state.
CREATE FUNCTION city_move_assert(p_city uuid) RETURNS void
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
DECLARE
    fence text;
BEGIN
    IF p_city IS NULL OR to_regclass('public.route_fence') IS NULL THEN
        RETURN;
    END IF;
    PERFORM pg_advisory_xact_lock_shared(public.zr_fence_key('beauty', p_city));
    SELECT state INTO fence FROM public.route_fence
    WHERE domain_code = 'beauty' AND city_id = p_city FOR SHARE;
    IF fence <> 'OPEN' THEN
        RAISE EXCEPTION 'city % does not take writes here (%)', p_city, fence USING ERRCODE = 'ZR001';
    END IF;
END $$;

-- True when this database gave the city away and the update only removes the client contact snapshot (V20).
CREATE FUNCTION city_contact_erasure(p_city uuid, p_old jsonb, p_new jsonb) RETURNS boolean
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
BEGIN
    IF to_regclass('public.route_fence') IS NULL
            OR coalesce(p_new ->> 'client_name', p_new ->> 'client_phone_masked', p_new ->> 'client_contact_source') IS NOT NULL
            OR p_old - '{client_name,client_phone_masked,client_contact_source}'::text[]
               <> p_new - '{client_name,client_phone_masked,client_contact_source}'::text[] THEN
        RETURN false;
    END IF;
    RETURN EXISTS (SELECT 1 FROM public.route_fence
                   WHERE domain_code = 'beauty' AND city_id = p_city AND state = 'MOVED');
END $$;

-- False while a city is being copied: retention waits, so that source and target do not diverge.
CREATE FUNCTION city_erasable(p_city uuid) RETURNS boolean
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
BEGIN
    IF p_city IS NULL OR to_regclass('public.route_fence') IS NULL THEN
        RETURN true;
    END IF;
    RETURN NOT EXISTS (SELECT 1 FROM public.route_fence
                       WHERE domain_code = 'beauty' AND city_id = p_city AND state IN ('FENCED', 'IMPORTING'));
END $$;

-- TG_ARGV empty: the row's own city_id. Otherwise (reference column, parent table) holding the city.
CREATE FUNCTION city_move_guard() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
DECLARE
    version jsonb;
    city uuid;
BEGIN
    FOR version IN SELECT v FROM (VALUES (CASE WHEN TG_OP <> 'INSERT' THEN to_jsonb(OLD) END),
                                         (CASE WHEN TG_OP <> 'DELETE' THEN to_jsonb(NEW) END)) t(v)
                   WHERE v IS NOT NULL LOOP
        IF TG_NARGS = 0 THEN
            city := (version ->> 'city_id')::uuid;
        ELSE
            EXECUTE format('SELECT city_id FROM public.%I WHERE id = $1', TG_ARGV[1])
                INTO city USING (version ->> TG_ARGV[0])::uuid;
        END IF;
        -- A retained copy of a moved visit still obeys contact erasure: only the contact snapshot may be removed.
        IF TG_OP = 'UPDATE' AND TG_TABLE_NAME LIKE 'appointment_request%' AND public.city_contact_erasure(city,
                to_jsonb(OLD), to_jsonb(NEW)) THEN
            CONTINUE;
        END IF;
        PERFORM public.city_move_assert(city);
    END LOOP;
    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;
    RETURN NEW;
END $$;

-- The name sorts last, so it sees the city_id that the city_key_fill trigger derived.
DO $$
DECLARE t record;
BEGIN
    FOR t IN SELECT * FROM city_move_catalog() WHERE placement = 'city' AND table_name <> 'event_inbox' LOOP
        EXECUTE format('CREATE TRIGGER zz_city_move_guard BEFORE INSERT OR UPDATE OR DELETE ON public.%I '
                       'FOR EACH ROW EXECUTE FUNCTION city_move_guard(%s)', t.table_name,
                       CASE WHEN t.via_table IS NULL THEN ''
                            ELSE format('%L, %L', t.via_column, t.via_table) END);
    END LOOP;
END $$;

-- Removing a device must keep working: queued deliveries of a city that left this shard are the retained copy.
CREATE OR REPLACE FUNCTION notification_device_purge_deliveries() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
    DELETE FROM notification_outbox WHERE device_id = OLD.id AND city_open(city_id);
    RETURN NULL;
END;
$$;
