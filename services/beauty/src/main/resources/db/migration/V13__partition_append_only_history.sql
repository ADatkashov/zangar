-- Monthly RANGE(created_at) partitioning of append-only history (docs/database/PARTITIONING.md).
-- Partitioned: appointment_event, control_audit_log. No row is copied: each existing table is attached as the
-- "<name>_history" partition that holds everything before the next month. Calendar and reservation tables
-- (exclusion constraints) stay unpartitioned.
--
-- Locks: ACCESS EXCLUSIVE on the two tables for the whole (single, atomic) transaction, held for the time of one
-- (id, created_at) index build plus one validation scan per table. Writers wait; nothing is lost. lock_timeout aborts
-- the migration instead of queueing all traffic behind a long transaction: then just run it again.
SET LOCAL lock_timeout = '10s';
-- Same order as the writers take them, to avoid deadlocks.
LOCK TABLE appointment_request IN SHARE ROW EXCLUSIVE MODE;
LOCK TABLE appointment_event, control_audit_log IN ACCESS EXCLUSIVE MODE;

-- Turns an existing heap table into the first ("history") partition of a new RANGE(created_at) parent with the same
-- name, without copying a single row. Columns, defaults, CHECKs, FKs, indexes, triggers, grants, owner and the id
-- sequence move to the parent. A helper of this migration only: dropped before it commits (no TEMP privilege is needed).
CREATE FUNCTION partition_convert(p_table text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE
    history text := p_table || '_history';
    rel regclass := format('public.%I', p_table)::regclass;
    id_seq text := pg_get_serial_sequence(format('public.%I', p_table), 'id');
    table_owner name;
    primary_key name;
    index_names name[];
    index_defs text[];
    fk_defs text[];
    trigger_defs text[];
    row_triggers name[];
    grantees text[];
    privileges text[];
    before_rows bigint;
    newest timestamptz;
    boundary timestamptz;
    after_rows bigint;
    i integer;
BEGIN
    IF id_seq IS NULL OR EXISTS (SELECT 1 FROM pg_index WHERE indrelid = rel AND indisunique AND NOT indisprimary)
       OR EXISTS (SELECT 1 FROM pg_constraint WHERE confrelid = rel)
       OR EXISTS (SELECT 1 FROM pg_attribute WHERE attrelid = rel AND attacl IS NOT NULL) THEN
        RAISE EXCEPTION 'table % has a feature this conversion does not preserve', p_table;
    END IF;
    -- The history partition ends at the start of the month after the newest row (and never before next month).
    -- Read into variables first: no query on the table may still be open when it is altered.
    EXECUTE format('SELECT count(*), max(created_at) FROM %s', rel) INTO before_rows, newest;
    boundary := (date_trunc('month', greatest(now(), coalesce(newest, now())) AT TIME ZONE 'UTC') + interval '1 month')
                AT TIME ZONE 'UTC';
    SELECT pg_get_userbyid(relowner) INTO table_owner FROM pg_class WHERE oid = rel;
    SELECT conname INTO STRICT primary_key FROM pg_constraint WHERE conrelid = rel AND contype = 'p';
    SELECT array_agg(c.relname ORDER BY c.relname), array_agg(pg_get_indexdef(x.indexrelid) ORDER BY c.relname)
      INTO index_names, index_defs FROM pg_index x JOIN pg_class c ON c.oid = x.indexrelid
     WHERE x.indrelid = rel AND NOT x.indisprimary;
    SELECT array_agg(format('ADD CONSTRAINT %I %s', conname, pg_get_constraintdef(oid)) ORDER BY conname)
      INTO fk_defs FROM pg_constraint WHERE conrelid = rel AND contype = 'f';
    SELECT array_agg(pg_get_triggerdef(oid) ORDER BY tgname), array_agg(tgname ORDER BY tgname) FILTER (WHERE (tgtype & 1) = 1)
      INTO trigger_defs, row_triggers FROM pg_trigger WHERE tgrelid = rel AND NOT tgisinternal;
    SELECT array_agg(CASE WHEN a.grantee = 0 THEN 'PUBLIC' ELSE quote_ident(pg_get_userbyid(a.grantee)) END),
           array_agg(a.privilege_type)
      INTO grantees, privileges FROM pg_class c, aclexplode(c.relacl) a WHERE c.oid = rel AND a.grantee <> c.relowner;

    EXECUTE format('ALTER TABLE public.%I RENAME TO %I', p_table, history);
    FOR i IN 1 .. coalesce(array_length(index_names, 1), 0) LOOP
        EXECUTE format('ALTER INDEX public.%I RENAME TO %I', index_names[i], index_names[i] || '_history');
    END LOOP;
    -- A unique key of a partitioned table must contain the partition key.
    EXECUTE format('ALTER TABLE public.%I DROP CONSTRAINT %I', history, primary_key);
    EXECUTE format('ALTER TABLE public.%I ADD CONSTRAINT %I PRIMARY KEY (id, created_at)', history, history || '_pkey');

    EXECUTE format('CREATE TABLE public.%I (LIKE public.%I INCLUDING DEFAULTS INCLUDING CONSTRAINTS INCLUDING COMMENTS '
                   'INCLUDING STORAGE) PARTITION BY RANGE (created_at)', p_table, history);
    EXECUTE format('ALTER TABLE public.%I OWNER TO %I', p_table, table_owner);
    EXECUTE format('ALTER TABLE public.%I ADD CONSTRAINT %I PRIMARY KEY (id, created_at)', p_table, primary_key);
    FOR i IN 1 .. coalesce(array_length(index_defs, 1), 0) LOOP
        EXECUTE index_defs[i];
    END LOOP;
    FOR i IN 1 .. coalesce(array_length(fk_defs, 1), 0) LOOP
        EXECUTE format('ALTER TABLE public.%I %s', p_table, fk_defs[i]);
    END LOOP;
    -- The sequence belongs to the parent, so it survives any partition and keeps counting from its current value.
    EXECUTE format('ALTER SEQUENCE %s OWNED BY public.%I.id', id_seq, p_table);
    FOR i IN 1 .. coalesce(array_length(row_triggers, 1), 0) LOOP
        EXECUTE format('DROP TRIGGER %I ON public.%I', row_triggers[i], history);
    END LOOP;
    FOR i IN 1 .. coalesce(array_length(trigger_defs, 1), 0) LOOP
        EXECUTE trigger_defs[i];
    END LOOP;
    FOR i IN 1 .. coalesce(array_length(grantees, 1), 0) LOOP
        EXECUTE format('GRANT %s ON public.%I TO %s', privileges[i], p_table, grantees[i]);
        EXECUTE format('REVOKE %s ON public.%I FROM %s', privileges[i], history, grantees[i]);
    END LOOP;

    EXECUTE format('ALTER TABLE public.%I ATTACH PARTITION public.%I FOR VALUES FROM (MINVALUE) TO (%L)',
                   p_table, history, boundary);
    EXECUTE format('CREATE TABLE public.%I PARTITION OF public.%I DEFAULT', p_table || '_default', p_table);
    EXECUTE format('SELECT count(*) FROM public.%I', p_table) INTO after_rows;
    IF after_rows <> before_rows THEN
        RAISE EXCEPTION 'row count of % changed: % -> %', p_table, before_rows, after_rows;
    END IF;
END;
$$;

SELECT partition_convert('appointment_event');
SELECT partition_convert('control_audit_log');
DROP FUNCTION partition_convert(text);

-- control_audit_log: the row trigger moved to the parent (inherited by every partition); TRUNCATE is per table.
CREATE TRIGGER control_audit_log_no_truncate BEFORE TRUNCATE ON control_audit_log_default
    FOR EACH STATEMENT EXECUTE FUNCTION control_audit_log_immutable();

-- Partition bounds of a table (catalog read only). lo/hi NULL = MINVALUE / default partition.
CREATE FUNCTION partition_bounds(p_parent regclass)
RETURNS TABLE (part regclass, is_default boolean, lo timestamptz, hi timestamptz)
LANGUAGE sql STABLE SET search_path = pg_catalog, public, pg_temp AS $$
    SELECT c.oid::regclass, b.expr = 'DEFAULT',
           substring(b.expr FROM 'FROM \(''([^'']+)''\)')::timestamptz,
           substring(b.expr FROM 'TO \(''([^'']+)''\)')::timestamptz
    FROM pg_inherits i
    JOIN pg_class c ON c.oid = i.inhrelid
    CROSS JOIN LATERAL (SELECT pg_get_expr(c.relpartbound, c.oid) AS expr) b
    WHERE i.inhparent = p_parent
$$;

-- The only DDL the runtime role can trigger: add missing monthly partitions (UTC months) from the current month up to
-- p_months_ahead, for an allowlisted set of tables. Idempotent, serialized by an advisory lock, never drops anything.
CREATE FUNCTION partition_ensure_months(p_parent text, p_months_ahead integer) RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
SET timezone = 'UTC' SET datestyle = 'ISO, YMD' SET lock_timeout = '5s'
AS $$
DECLARE
    month_start timestamptz;
    month_end timestamptz;
    child text;
    created integer := 0;
BEGIN
    IF p_parent IS NULL OR p_parent NOT IN ('appointment_event', 'control_audit_log') THEN
        RAISE EXCEPTION 'table % is not managed', p_parent USING ERRCODE = 'insufficient_privilege';
    END IF;
    IF p_months_ahead IS NULL OR p_months_ahead NOT BETWEEN 0 AND 36 THEN
        RAISE EXCEPTION 'months ahead must be between 0 and 36' USING ERRCODE = 'invalid_parameter_value';
    END IF;
    PERFORM pg_advisory_xact_lock(hashtextextended('zangar.partitions', 0));
    FOR i IN 0 .. p_months_ahead LOOP
        month_start := date_trunc('month', now()) + make_interval(months => i);
        month_end := month_start + interval '1 month';
        CONTINUE WHEN EXISTS (SELECT 1 FROM partition_bounds(format('public.%I', p_parent)::regclass) b
            WHERE NOT b.is_default AND (b.lo IS NULL OR b.lo <= month_start) AND (b.hi IS NULL OR b.hi >= month_end));
        child := p_parent || to_char(month_start, '"_y"YYYY"m"MM');
        BEGIN
            EXECUTE format('CREATE TABLE public.%I PARTITION OF public.%I FOR VALUES FROM (%L) TO (%L)',
                           child, p_parent, month_start, month_end);
            IF p_parent = 'control_audit_log' THEN
                -- Statement triggers are not inherited by partitions: keep TRUNCATE forbidden on each one.
                EXECUTE format('CREATE TRIGGER control_audit_log_no_truncate BEFORE TRUNCATE ON public.%I '
                               'FOR EACH STATEMENT EXECUTE FUNCTION control_audit_log_immutable()', child);
            END IF;
            created := created + 1;
        EXCEPTION WHEN check_violation THEN
            -- Rows of that month are already in the default partition: an operator moves them (docs/database/PARTITIONING.md).
            RAISE WARNING 'default partition of % holds rows of %; partition not created', p_parent, child;
        END;
    END LOOP;
    RETURN created;
END;
$$;

-- Numbers for monitoring: whole future months covered (-1: not even the current one) and rows caught by the default partition.
CREATE FUNCTION partition_status()
RETURNS TABLE (parent text, months_ahead integer, default_rows bigint)
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
SET timezone = 'UTC' SET datestyle = 'ISO, YMD'
AS $$
BEGIN
    FOREACH parent IN ARRAY ARRAY['appointment_event', 'control_audit_log'] LOOP
        months_ahead := -1;
        WHILE months_ahead < 120 AND EXISTS (SELECT 1 FROM partition_bounds(format('public.%I', parent)::regclass) b
                WHERE NOT b.is_default
                  AND (b.lo IS NULL OR b.lo <= date_trunc('month', now()) + make_interval(months => months_ahead + 1))
                  AND (b.hi IS NULL OR b.hi >= date_trunc('month', now()) + make_interval(months => months_ahead + 2))) LOOP
            months_ahead := months_ahead + 1;
        END LOOP;
        EXECUTE format('SELECT count(*) FROM public.%I', parent || '_default') INTO default_rows;
        RETURN NEXT;
    END LOOP;
END;
$$;
REVOKE ALL ON FUNCTION partition_bounds(regclass) FROM PUBLIC;
REVOKE ALL ON FUNCTION partition_ensure_months(text, integer) FROM PUBLIC;
REVOKE ALL ON FUNCTION partition_status() FROM PUBLIC;

-- Partitions for the next three months exist before the first request; the application keeps the horizon afterwards.
SELECT partition_ensure_months('appointment_event', 3);
SELECT partition_ensure_months('control_audit_log', 3);
