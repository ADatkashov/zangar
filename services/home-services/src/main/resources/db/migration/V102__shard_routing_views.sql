-- ADR-024: what one instance serving several home shards needs from each database
-- (docs/database/SHARD_ROUTING.md). No row changes. Nothing differs on a single shard.
SET LOCAL lock_timeout = '10s';

-- Cities whose rows on this shard are not the live ones: given away (the retained copy) or still arriving.
-- Only a routing instance asks (it sets zr.routed on its connections); owners and definer functions see everything.
CREATE FUNCTION zr_cities_not_served() RETURNS uuid[]
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
DECLARE
    hidden uuid[] := '{}';
BEGIN
    IF current_setting('zr.routed', true) IS NOT DISTINCT FROM 'on' AND to_regclass('public.route_fence') IS NOT NULL THEN
        SELECT coalesce(array_agg(city_id), '{}') INTO hidden FROM public.route_fence
        WHERE domain_code = 'home' AND state IN ('MOVED', 'IMPORTING');
    END IF;
    RETURN hidden;
END $$;

-- Reads of city rows skip those cities, so merged lists never show a retained copy. Writes stay with the fence
-- trigger of V100, which refuses them with an error.
-- The policies are created switched off: an enabled policy reads city_id, which costs the popularity counts their
-- index-only scans even on a database that never moves a city. The city move switches them on (below) on both shards.
DO $$
DECLARE t record;
BEGIN
    FOR t IN SELECT c.table_name FROM city_move_catalog() c
             JOIN information_schema.columns i ON i.table_schema = 'public' AND i.table_name = c.table_name
                  AND i.column_name = 'city_id'
             WHERE c.placement = 'city' LOOP
        EXECUTE format('CREATE POLICY zr_served ON public.%I FOR SELECT USING '
                       '(city_id IS NULL OR city_id <> ALL ((SELECT zr_cities_not_served())::uuid[]))', t.table_name);
        EXECUTE format('CREATE POLICY zr_insert ON public.%I FOR INSERT WITH CHECK (true)', t.table_name);
        EXECUTE format('CREATE POLICY zr_update ON public.%I FOR UPDATE USING (true) WITH CHECK (true)', t.table_name);
        EXECUTE format('CREATE POLICY zr_delete ON public.%I FOR DELETE USING (true)', t.table_name);
    END LOOP;
END $$;

-- Called by the city move before it copies anything, one table per transaction so that no lock is held while the
-- next is awaited. Only the migration owner may call it.
CREATE FUNCTION zr_hide_unserved_rows(p_table text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp SET lock_timeout = '5s' AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_policies
               WHERE schemaname = 'public' AND tablename = p_table AND policyname = 'zr_served') THEN
        EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', p_table);
    END IF;
END $$;
REVOKE EXECUTE ON FUNCTION zr_hide_unserved_rows(text) FROM PUBLIC;

-- A company lives on one shard: its cabinet, its specialists' calendars and every order of its services are decided
-- by the shard of its profile city. So a city moves only when no company is split by it. Only counts leave this.
CREATE OR REPLACE FUNCTION city_move_blockers(p_city uuid) RETURNS SETOF text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
    SELECT format('%s companies of this city offer services or employ specialists of another city', n)
    FROM (SELECT count(*) AS n FROM public.partner p WHERE public.city_id_of(p.city) = p_city AND (
            EXISTS (SELECT 1 FROM public.service_offer o WHERE o.partner_id = p.id AND o.city_id IS DISTINCT FROM p_city)
            OR EXISTS (SELECT 1 FROM public.specialist s WHERE s.partner_id = p.id
                       AND s.city_id IS DISTINCT FROM p_city))) a
    WHERE n > 0
    UNION ALL
    SELECT format('%s companies offer services or employ specialists here but have another profile city', n)
    FROM (SELECT count(*) AS n FROM public.partner p WHERE public.city_id_of(p.city) IS DISTINCT FROM p_city AND (
            EXISTS (SELECT 1 FROM public.service_offer o WHERE o.partner_id = p.id AND o.city_id = p_city)
            OR EXISTS (SELECT 1 FROM public.specialist s WHERE s.partner_id = p.id AND s.city_id = p_city))) b
    WHERE n > 0
    UNION ALL
    SELECT format('%s orders link this city with a service or specialist of another city', n)
    FROM (SELECT count(*) AS n FROM public.booking_request b
          LEFT JOIN public.service_offer o ON o.id = b.offer_id
          LEFT JOIN public.specialist s ON s.id = b.specialist_id
          WHERE (b.city_id = p_city AND (o.city_id <> p_city OR s.city_id <> p_city))
             OR (b.city_id <> p_city AND (o.city_id = p_city OR s.city_id = p_city))) c
    WHERE n > 0
$$;

-- The same rule while the domain is split (SQLSTATE ZR001, answered as 503).
CREATE OR REPLACE FUNCTION one_city_specialists_guard() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
DECLARE
    split boolean;
    home uuid;
BEGIN
    split := EXISTS (SELECT 1 FROM public.home_read_copy) OR EXISTS (SELECT 1 FROM public.home_replica_peer);
    -- route_fence exists only with routing installed, and plpgsql plans an expression as a whole.
    IF NOT split AND to_regclass('public.route_fence') IS NOT NULL THEN
        split := EXISTS (SELECT 1 FROM public.route_fence WHERE domain_code = 'home' AND state <> 'OPEN');
    END IF;
    IF NOT split THEN
        RETURN NEW;
    END IF;
    IF TG_TABLE_NAME = 'partner' THEN
        home := public.city_id_of(NEW.city);
        split := EXISTS (SELECT 1 FROM public.service_offer o
                         WHERE o.partner_id = NEW.id AND o.city_id IS DISTINCT FROM home);
    ELSE
        SELECT public.city_id_of(p.city) INTO home FROM public.partner p WHERE p.id = NEW.partner_id;
        split := NEW.city_id IS DISTINCT FROM home;
    END IF;
    IF split THEN
        RAISE EXCEPTION 'a company cannot span cities of different shards' USING ERRCODE = 'ZR001';
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER zz_one_city_company BEFORE UPDATE OF city ON partner
    FOR EACH ROW WHEN (OLD.city IS DISTINCT FROM NEW.city) EXECUTE FUNCTION one_city_specialists_guard();

-- A city is between two shards: its rows take no writes on either, so work that must reach all of a person's rows
-- waits (account deletion).
CREATE FUNCTION home_city_move_running() RETURNS boolean
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
BEGIN
    IF to_regclass('public.route_fence') IS NULL THEN
        RETURN false;
    END IF;
    RETURN EXISTS (SELECT 1 FROM public.route_fence WHERE domain_code = 'home' AND state IN ('FENCED', 'IMPORTING'));
END $$;
