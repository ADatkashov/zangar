-- Installed into every domain shard, before the domain's own migrations.

CREATE TABLE zr_database_identity (
    singleton   boolean PRIMARY KEY DEFAULT true CHECK (singleton),
    domain_code text    NOT NULL
);

CREATE TABLE route_fence (
    domain_code     text        NOT NULL,
    city_id         uuid        NOT NULL,
    routing_version bigint      NOT NULL,
    state           text        NOT NULL CHECK (state IN ('OPEN', 'FENCED', 'IMPORTING', 'MOVED')),
    migration_id    uuid,
    updated_at      timestamptz NOT NULL DEFAULT current_timestamp,
    PRIMARY KEY (domain_code, city_id)
);

-- Row share locks alone can starve a waiting update under continuous writes. The advisory lock queues fairly:
-- once a fence change waits, new writers wait behind it.
CREATE FUNCTION zr_fence_key(p_domain text, p_city uuid) RETURNS bigint LANGUAGE sql IMMUTABLE AS
$$ SELECT hashtextextended('zr-fence:' || p_domain || ':' || p_city::text, 0) $$;

CREATE FUNCTION zr_lock_fence_change() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    PERFORM pg_advisory_xact_lock(zr_fence_key(NEW.domain_code, NEW.city_id));
    RETURN NEW;
END $$;
CREATE TRIGGER zr_fence_change BEFORE INSERT OR UPDATE ON route_fence
    FOR EACH ROW EXECUTE FUNCTION zr_lock_fence_change();

-- Write check. FOR SHARE holds the fence row until commit, so a concurrent fence change waits for every
-- in-flight writer and every later writer sees the new state. SQLSTATE ZR001 = stale or fenced route.
CREATE FUNCTION zr_assert_write(p_domain text, p_city uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
    f route_fence%ROWTYPE;
BEGIN
    PERFORM pg_advisory_xact_lock_shared(zr_fence_key(p_domain, p_city));
    SELECT * INTO f FROM route_fence WHERE domain_code = p_domain AND city_id = p_city FOR SHARE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'no route fence for % %', p_domain, p_city USING ERRCODE = 'ZR001';
    END IF;
    IF f.state = 'IMPORTING' AND f.migration_id::text = current_setting('zr.migration', true) THEN
        RETURN;
    END IF;
    IF f.state <> 'OPEN'
        OR p_domain IS DISTINCT FROM current_setting('zr.domain', true)
        OR p_city::text IS DISTINCT FROM current_setting('zr.city', true)
        OR f.routing_version::text IS DISTINCT FROM current_setting('zr.version', true) THEN
        RAISE EXCEPTION 'write rejected for % %: fence % v%, session v%', p_domain, p_city, f.state,
            f.routing_version, current_setting('zr.version', true) USING ERRCODE = 'ZR001';
    END IF;
END $$;

-- Read check: a shard that no longer (or does not yet) own the city refuses to serve it.
CREATE FUNCTION zr_assert_read(p_domain text, p_city uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER AS $$
BEGIN
    PERFORM 1 FROM route_fence WHERE domain_code = p_domain AND city_id = p_city AND state IN ('OPEN', 'FENCED');
    IF NOT FOUND THEN
        RAISE EXCEPTION 'shard does not own % %', p_domain, p_city USING ERRCODE = 'ZR001';
    END IF;
END $$;

-- Definer functions resolve names in this schema only; pg_temp is listed last so a caller's objects never shadow it.
DO $$
BEGIN
    EXECUTE format('ALTER FUNCTION zr_assert_write(text, uuid) SET search_path = pg_catalog, %I, pg_temp', current_schema());
    EXECUTE format('ALTER FUNCTION zr_assert_read(text, uuid) SET search_path = pg_catalog, %I, pg_temp', current_schema());
END $$;

-- Row trigger: TG_ARGV[0] = domain code, TG_ARGV[1] = city uuid column.
CREATE FUNCTION zr_guard_row() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP <> 'INSERT' THEN
        PERFORM zr_assert_write(TG_ARGV[0], (to_jsonb(OLD) ->> TG_ARGV[1])::uuid);
    END IF;
    IF TG_OP <> 'DELETE' THEN
        PERFORM zr_assert_write(TG_ARGV[0], (to_jsonb(NEW) ->> TG_ARGV[1])::uuid);
        RETURN NEW;
    END IF;
    RETURN OLD;
END $$;

CREATE FUNCTION zr_reject_truncate() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'TRUNCATE is not allowed on a routed table' USING ERRCODE = 'ZR001';
END $$;

-- Domain migrations call this for every city-owned table.
CREATE FUNCTION zr_guard_table(p_table regclass, p_domain text, p_city_column text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
    EXECUTE format('CREATE TRIGGER zr_fence BEFORE INSERT OR UPDATE OR DELETE ON %s '
        'FOR EACH ROW EXECUTE FUNCTION zr_guard_row(%L, %L)', p_table, p_domain, p_city_column);
    EXECUTE format('CREATE TRIGGER zr_fence_truncate BEFORE TRUNCATE ON %s '
        'FOR EACH STATEMENT EXECUTE FUNCTION zr_reject_truncate()', p_table);
END $$;

CREATE TABLE event_outbox (
    id              uuid        PRIMARY KEY,
    domain_code     text        NOT NULL,
    city_id         uuid,
    event_type      text        NOT NULL,
    aggregate_id    text        NOT NULL,
    payload         jsonb       NOT NULL,
    created_at      timestamptz NOT NULL DEFAULT current_timestamp,
    attempts        integer     NOT NULL DEFAULT 0,
    next_attempt_at timestamptz NOT NULL DEFAULT current_timestamp,
    published_at    timestamptz,
    dead_at         timestamptz,
    last_error      text
);
CREATE INDEX idx_outbox_due ON event_outbox (next_attempt_at, created_at)
    WHERE published_at IS NULL AND dead_at IS NULL;

CREATE TABLE event_inbox (
    consumer    text        NOT NULL,
    event_id    uuid        NOT NULL,
    city_id     uuid,
    received_at timestamptz NOT NULL DEFAULT current_timestamp,
    PRIMARY KEY (consumer, event_id)
);

-- A city-bound event or inbox mark may only be created by the current owner of the city.
CREATE FUNCTION zr_guard_event() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    v_domain text;
BEGIN
    IF NEW.city_id IS NOT NULL THEN
        SELECT domain_code INTO v_domain FROM zr_database_identity;
        PERFORM zr_assert_write(v_domain, NEW.city_id);
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER zr_fence_insert BEFORE INSERT ON event_outbox FOR EACH ROW EXECUTE FUNCTION zr_guard_event();
CREATE TRIGGER zr_fence_insert BEFORE INSERT ON event_inbox FOR EACH ROW EXECUTE FUNCTION zr_guard_event();
