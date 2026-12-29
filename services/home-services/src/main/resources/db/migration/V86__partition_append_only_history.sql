-- Monthly RANGE(created_at) partitioning of append-only history (docs/database/PARTITIONING.md).
-- Partitioned: booking_event, control_audit_log, mkt_campaign_event, realtime_event. No row is copied: each existing
-- table is attached as the "<name>_history" partition that holds everything before the next month.
--
-- Locks: ACCESS EXCLUSIVE on the four tables and notification_seen for the whole (single, atomic) transaction, held for
-- the time of one (id, created_at) index build plus one validation scan per table. Writers wait; nothing is lost.
-- lock_timeout aborts the migration instead of queueing all traffic behind a long transaction: then just run it again.
SET LOCAL lock_timeout = '10s';
-- Same order as the writers take them, to avoid deadlocks.
LOCK TABLE booking_request, mkt_campaign IN SHARE ROW EXCLUSIVE MODE;
LOCK TABLE notification_seen, booking_event, control_audit_log, mkt_campaign_event, realtime_event IN ACCESS EXCLUSIVE MODE;

-- A foreign key cannot reference booking_event(id) alone any more (the key is (id, created_at)); replaced by triggers below.
ALTER TABLE notification_seen DROP CONSTRAINT notification_seen_event_id_fkey;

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

SELECT partition_convert('booking_event');
SELECT partition_convert('control_audit_log');
SELECT partition_convert('mkt_campaign_event');
SELECT partition_convert('realtime_event');
DROP FUNCTION partition_convert(text);

-- Trigger functions that branch on the table name learn it from the trigger argument (bodies otherwise unchanged).
CREATE OR REPLACE FUNCTION enqueue_home_push() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    booking uuid;
    target uuid;
    kind text;
    actor text;
    owner_sub text;
    -- A partition's own name would be reported for a partitioned table, so its trigger passes the table name.
    source text := coalesce(TG_ARGV[0], TG_TABLE_NAME);
BEGIN
    IF source = 'booking_event' THEN
        booking := NEW.booking_id;
        kind := NEW.action;
        actor := NEW.actor_role;
    ELSIF source = 'business_application_event' THEN
        IF NEW.status <> 'SUBMITTED' THEN RETURN NEW; END IF;
        kind := 'application_submitted';
        target := NEW.application_id;
        actor := 'business';
    ELSIF source = 'dispute_message' THEN
        SELECT booking_id INTO booking FROM dispute WHERE id = NEW.dispute_id;
        target := NEW.dispute_id;
        kind := 'dispute_message';
        actor := NEW.author_role;
    ELSE
        SELECT owner_subject INTO owner_sub FROM support_request WHERE id = NEW.support_id;
        target := NEW.support_id;
        kind := 'support_message';
        actor := NEW.author_role;
    END IF;

    INSERT INTO notification_outbox(event_key,action,booking_id,target_id,device_id,subject,app)
    SELECT source || ':' || NEW.id, kind, booking, target, d.id, d.subject, d.app
    FROM notification_device d
    LEFT JOIN booking_request b ON b.id = booking
    LEFT JOIN notification_preference p ON p.subject = d.subject AND p.app = d.app
    WHERE coalesce(p.push_enabled,true) AND (
        (d.app = 'client' AND actor <> 'consumer' AND d.subject = b.consumer_subject)
        OR (d.app = 'business' AND actor <> 'business' AND kind NOT IN ('photo_requested','photo_uploaded')
            AND EXISTS (SELECT FROM partner_member m WHERE m.partner_id = b.partner_id AND m.subject = d.subject))
        OR (d.app = 'pro' AND actor <> 'pro' AND kind IN ('assign','reschedule','cancel','estimate_approved',
            'estimate_rejected','completion_confirmed','review','dispute_opened','dispute_resolved','dispute_rejected','dispute_message')
            AND EXISTS (SELECT FROM specialist s WHERE s.id = b.specialist_id AND s.active AND NOT s.restricted AND s.subject = d.subject))
        OR (d.app = 'control' AND actor <> 'control' AND kind IN ('dispute_opened','problem_reported',
            'application_submitted','dispute_message','support_message'))
        OR (actor = 'control' AND d.subject = owner_sub AND d.app IN ('client','pro'))
    ) ON CONFLICT DO NOTHING;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION realtime_on_change() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE r record;
BEGIN
    CASE coalesce(TG_ARGV[0], TG_TABLE_NAME)
    WHEN 'booking_event' THEN
        PERFORM realtime_order('order', NEW.action, NEW.booking_id, NULL, 'ORDERS_READ');
    WHEN 'booking_request' THEN
        -- Sharing ends with the trip itself, whoever ended it.
        IF NEW.status <> 'en_route' OR NEW.specialist_id IS DISTINCT FROM OLD.specialist_id THEN
            DELETE FROM specialist_location WHERE booking_id = NEW.id;
        END IF;
        IF NEW.specialist_id IS DISTINCT FROM OLD.specialist_id THEN
            PERFORM realtime_order('order', 'assignment', NEW.id, NULL, 'ORDERS_READ', OLD.specialist_id);
        ELSIF NEW.status IS DISTINCT FROM OLD.status OR NEW.slot_start IS DISTINCT FROM OLD.slot_start THEN
            PERFORM realtime_order('order', 'changed', NEW.id, NULL, 'ORDERS_READ');
        END IF;
    WHEN 'dispute_message' THEN
        SELECT booking_id INTO r FROM dispute WHERE id = NEW.dispute_id;
        PERFORM realtime_order('chat', 'dispute_message', r.booking_id, NEW.dispute_id, 'DISPUTES_RESOLVE');
    WHEN 'support_request', 'support_message' THEN
        IF TG_TABLE_NAME = 'support_request' THEN
            SELECT NEW.id AS id, NEW.owner_subject AS owner, NEW.booking_id AS booking INTO r;
        ELSE
            SELECT id, owner_subject AS owner, booking_id AS booking INTO r FROM support_request WHERE id = NEW.support_id;
        END IF;
        PERFORM realtime_emit('chat', TG_TABLE_NAME, r.booking, r.id, NULL, NULL, NULL, NULL, r.owner, 'client,pro', 'ANY');
    WHEN 'payment_intent' THEN
        PERFORM realtime_order('payment', NEW.status, NEW.order_id, NEW.id, 'ORDERS_READ');
    WHEN 'payment_return' THEN
        SELECT order_id INTO r FROM payment_intent WHERE id = NEW.intent_id;
        PERFORM realtime_order('payment', 'return_' || NEW.state, r.order_id, NEW.intent_id, 'ORDERS_READ');
    WHEN 'review' THEN
        PERFORM realtime_order('review', 'review', NEW.booking_id, NEW.id, 'ORDERS_READ');
    WHEN 'review_reply', 'review_complaint' THEN
        SELECT booking_id INTO r FROM review WHERE id = NEW.review_id;
        PERFORM realtime_order('review', TG_TABLE_NAME, r.booking_id, NEW.review_id, 'ORDERS_READ');
    WHEN 'booking_control_note' THEN
        PERFORM realtime_emit('order', 'note', NEW.booking_id, NEW.id, NULL, NULL, NULL, NULL, NULL, NULL, 'ORDERS_READ');
    WHEN 'booking_call_session' THEN
        PERFORM realtime_order('order', 'call', NEW.booking_id, NEW.id, NULL);
    WHEN 'specialist' THEN
        PERFORM realtime_emit('availability', 'specialist', NULL, NEW.id, NULL, NEW.partner_id, NEW.id, NULL, NULL, NULL, 'ANY');
    WHEN 'partner_schedule' THEN
        IF TG_OP = 'DELETE' THEN r := OLD; ELSE r := NEW; END IF;
        PERFORM realtime_emit('availability', 'schedule', NULL, r.partner_id, NULL, r.partner_id, NULL, NULL, NULL, NULL, 'ANY');
    WHEN 'specialist_schedule' THEN
        IF TG_OP = 'DELETE' THEN r := OLD; ELSE r := NEW; END IF;
        PERFORM realtime_emit('availability', 'schedule', NULL, r.specialist_id, NULL,
                              (SELECT partner_id FROM specialist WHERE id = r.specialist_id), r.specialist_id, NULL, NULL, NULL, 'ANY');
    WHEN 'business_application_event' THEN
        SELECT subject INTO r FROM business_application WHERE id = NEW.application_id;
        PERFORM realtime_emit('application', lower(NEW.status), NULL, NEW.application_id, NULL, NULL, NULL, NULL,
                              r.subject, 'business', 'ANY');
    WHEN 'partner_member' THEN
        PERFORM realtime_emit('membership', 'member', NULL, NULL, NULL, NEW.partner_id, NULL, NULL, NEW.subject, 'business', 'ANY');
    WHEN 'notification_cursor', 'notification_seen' THEN
        PERFORM realtime_emit('notification', 'read', NULL, NULL, NULL, NULL, NULL, NULL, NEW.subject, NEW.app, NULL);
    WHEN 'specialist_location' THEN
        IF TG_OP = 'DELETE' THEN r := OLD; ELSE r := NEW; END IF;
        PERFORM realtime_order('location', CASE WHEN TG_OP = 'DELETE' THEN 'stopped' ELSE 'moved' END,
                               r.booking_id, NULL, 'ORDERS_READ');
    END CASE;
    RETURN NULL;
END;
$$;

DROP TRIGGER push_booking ON booking_event;
CREATE TRIGGER push_booking AFTER INSERT ON booking_event FOR EACH ROW EXECUTE FUNCTION enqueue_home_push('booking_event');
DROP TRIGGER realtime_booking_event ON booking_event;
CREATE TRIGGER realtime_booking_event AFTER INSERT ON booking_event FOR EACH ROW EXECUTE FUNCTION realtime_on_change('booking_event');

-- Replacement of notification_seen.event_id REFERENCES booking_event(id): same error code and constraint name.
-- SECURITY DEFINER because the row lock (as a foreign key takes it) needs a privilege the runtime role does not have.
CREATE FUNCTION notification_seen_event_exists() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
BEGIN
    IF NEW.event_id IS NOT NULL THEN
        PERFORM 1 FROM booking_event WHERE id = NEW.event_id FOR KEY SHARE;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'booking_event % does not exist', NEW.event_id
                USING ERRCODE = 'foreign_key_violation', CONSTRAINT = 'notification_seen_event_id_fkey', TABLE = 'notification_seen';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER notification_seen_event_exists BEFORE INSERT OR UPDATE OF event_id ON notification_seen
    FOR EACH ROW EXECUTE FUNCTION notification_seen_event_exists();

-- The referencing side: an event that somebody has seen cannot disappear (also not by TRUNCATE).
CREATE FUNCTION booking_event_keep_referenced() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
BEGIN
    IF TG_OP = 'TRUNCATE' THEN
        IF EXISTS (SELECT 1 FROM notification_seen) THEN
            RAISE EXCEPTION 'booking_event is referenced by notification_seen'
                USING ERRCODE = 'foreign_key_violation', CONSTRAINT = 'notification_seen_event_id_fkey';
        END IF;
    -- An UPDATE that moves a row to another partition also deletes it: only a really vanished id matters.
    ELSIF NOT EXISTS (SELECT 1 FROM booking_event WHERE id = OLD.id)
          AND EXISTS (SELECT 1 FROM notification_seen WHERE event_id = OLD.id) THEN
        RAISE EXCEPTION 'booking_event % is referenced by notification_seen', OLD.id
            USING ERRCODE = 'foreign_key_violation', CONSTRAINT = 'notification_seen_event_id_fkey';
    END IF;
    RETURN NULL;
END;
$$;
CREATE TRIGGER booking_event_keep_referenced AFTER DELETE OR UPDATE OF id ON booking_event
    FOR EACH ROW EXECUTE FUNCTION booking_event_keep_referenced();
CREATE TRIGGER booking_event_keep_referenced_truncate BEFORE TRUNCATE ON booking_event
    FOR EACH STATEMENT EXECUTE FUNCTION booking_event_keep_referenced();
-- Statement triggers are not inherited: a TRUNCATE of one partition needs the same guard on that partition.
CREATE TRIGGER booking_event_keep_referenced_truncate BEFORE TRUNCATE ON booking_event_history
    FOR EACH STATEMENT EXECUTE FUNCTION booking_event_keep_referenced();
CREATE TRIGGER booking_event_keep_referenced_truncate BEFORE TRUNCATE ON booking_event_default
    FOR EACH STATEMENT EXECUTE FUNCTION booking_event_keep_referenced();
REVOKE ALL ON FUNCTION notification_seen_event_exists() FROM PUBLIC;
REVOKE ALL ON FUNCTION booking_event_keep_referenced() FROM PUBLIC;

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
    IF p_parent IS NULL OR p_parent NOT IN ('booking_event', 'control_audit_log', 'mkt_campaign_event', 'realtime_event') THEN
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
            ELSIF p_parent = 'booking_event' THEN
                EXECUTE format('CREATE TRIGGER booking_event_keep_referenced_truncate BEFORE TRUNCATE ON public.%I '
                               'FOR EACH STATEMENT EXECUTE FUNCTION booking_event_keep_referenced()', child);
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
    FOREACH parent IN ARRAY ARRAY['booking_event', 'control_audit_log', 'mkt_campaign_event', 'realtime_event'] LOOP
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

-- Optional retention, OFF unless the application is configured for it. Only the realtime transport table: its rows are
-- already purged by age and carry no business or audit history. Drops whole months older than p_keep_months.
CREATE FUNCTION partition_drop_expired(p_parent text, p_keep_months integer) RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
SET timezone = 'UTC' SET datestyle = 'ISO, YMD' SET lock_timeout = '5s'
AS $$
DECLARE
    expired regclass;
    dropped integer := 0;
BEGIN
    IF p_parent IS DISTINCT FROM 'realtime_event' THEN
        RAISE EXCEPTION 'retention is not allowed for table %', p_parent USING ERRCODE = 'insufficient_privilege';
    END IF;
    IF p_keep_months IS NULL OR p_keep_months NOT BETWEEN 1 AND 120 THEN
        RAISE EXCEPTION 'months to keep must be between 1 and 120' USING ERRCODE = 'invalid_parameter_value';
    END IF;
    PERFORM pg_advisory_xact_lock(hashtextextended('zangar.partitions', 0));
    FOR expired IN SELECT b.part FROM partition_bounds('public.realtime_event'::regclass) b
            WHERE NOT b.is_default AND b.hi <= date_trunc('month', now()) - make_interval(months => p_keep_months) LOOP
        EXECUTE format('DROP TABLE %s', expired);
        dropped := dropped + 1;
    END LOOP;
    RETURN dropped;
END;
$$;
REVOKE ALL ON FUNCTION partition_drop_expired(text, integer) FROM PUBLIC;
REVOKE ALL ON FUNCTION partition_bounds(regclass) FROM PUBLIC;
REVOKE ALL ON FUNCTION partition_ensure_months(text, integer) FROM PUBLIC;
REVOKE ALL ON FUNCTION partition_status() FROM PUBLIC;

-- Partitions for the next three months exist before the first request; the application keeps the horizon afterwards.
SELECT partition_ensure_months('booking_event', 3);
SELECT partition_ensure_months('control_audit_log', 3);
SELECT partition_ensure_months('mkt_campaign_event', 3);
SELECT partition_ensure_months('realtime_event', 3);
