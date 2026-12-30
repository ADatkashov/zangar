-- Schema version of a shard, for the drift metric (docs/database/MONITORING.md). The runtime role has no right to read
-- Flyway history; this function returns only the highest applied version and the number of failed rows.
CREATE FUNCTION zr_schema_state(OUT version bigint, OUT failed bigint)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
DECLARE
    v_history regclass := to_regclass('public.flyway_schema_history');
BEGIN
    IF v_history IS NULL THEN
        -- The orchestrator keeps the domain history under the domain's name.
        SELECT to_regclass('public.flyway_history_' || domain_code) INTO v_history FROM public.zr_database_identity;
    END IF;
    IF v_history IS NOT NULL THEN
        EXECUTE format('SELECT max(split_part(version, ''.'', 1)::bigint) FILTER (WHERE success),'
                || ' count(*) FILTER (WHERE NOT success) FROM %s WHERE version IS NOT NULL', v_history)
            INTO version, failed;
    END IF;
END $$;
GRANT EXECUTE ON FUNCTION zr_schema_state() TO PUBLIC;
