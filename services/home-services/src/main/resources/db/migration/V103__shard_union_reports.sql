-- ADR-024: a Control report over several shards runs its own queries on the primary over every shard's rows
-- (docs/database/SHARD_ROUTING.md). The rows are gathered into temporary tables that shadow the real ones for one
-- transaction. The runtime login keeps no TEMP privilege: these functions create the tables, only for the tables
-- listed here, and they vanish with the transaction.
SET LOCAL lock_timeout = '10s';

-- Rows that each shard writes for itself: the city tables and the journals written beside city actions. Everything
-- else is read from the primary, its owner.
CREATE FUNCTION home_union_tables() RETURNS TABLE (table_name text, keyed boolean)
LANGUAGE sql STABLE SET search_path = pg_catalog, public, pg_temp AS $$
    SELECT c.table_name, true FROM public.city_move_catalog() c WHERE c.placement = 'city'
    UNION ALL
    SELECT j, false FROM unnest(ARRAY['control_audit_log', 'control_configuration_event', 'partner_member_audit',
                                      'payment_settings_audit', 'security_event']) j
$$;

-- City tables keep their indexes: their rows are disjoint between shards, and a row every shard was seeded with is
-- taken once.
CREATE FUNCTION home_union_begin(p_tables text[]) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
DECLARE t record;
BEGIN
    PERFORM public.home_replica_require_service();
    IF EXISTS (SELECT 1 FROM unnest(p_tables) n WHERE n NOT IN (SELECT u.table_name FROM public.home_union_tables() u)) THEN
        RAISE insufficient_privilege;
    END IF;
    FOR t IN SELECT u.table_name, u.keyed FROM public.home_union_tables() u WHERE u.table_name = ANY (p_tables) LOOP
        EXECUTE format('CREATE TEMPORARY TABLE %I (LIKE public.%I %s) ON COMMIT DROP', t.table_name, t.table_name,
                       CASE WHEN t.keyed THEN 'INCLUDING INDEXES' ELSE '' END);
        EXECUTE format('GRANT SELECT, INSERT ON pg_temp.%I TO %I', t.table_name, session_user);
    END LOOP;
END $$;

-- After the rows are in: a write that reached a gathered table by mistake must fail, not disappear with it.
CREATE FUNCTION home_union_seal(p_tables text[]) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
DECLARE t text;
BEGIN
    PERFORM public.home_replica_require_service();
    FOREACH t IN ARRAY p_tables LOOP
        EXECUTE format('REVOKE INSERT ON pg_temp.%I FROM %I', t, session_user);
    END LOOP;
END $$;
