-- ADR-025: Home's side of identity, cities and companies. Used only when zangar.global.identity|cities|companies are
-- switched on; with all of them off every table here stays empty and the functions answer "allowed". Expand-only.
SET LOCAL lock_timeout = '10s';

-- Withdrawals, opt-outs, message limits and quiet hours the platform published for a person. They only ever restrict, and they stay
-- in force when the switch is turned off again: a withdrawal already received is not forgotten.
CREATE TABLE global_restriction (
    subject text    NOT NULL CHECK (length(subject) BETWEEN 1 AND 128),
    kind    text    NOT NULL CHECK (kind IN ('marketing', 'notification', 'limit', 'quiet')),
    scope   text    NOT NULL,
    name    text    NOT NULL,
    value   integer,
    PRIMARY KEY (subject, kind, scope, name)
);

-- A deletion this service still has to act on: asked for by the platform, decided by it, or purged here and waiting
-- for it before the shared sign-in may be disabled. The row goes once the sign-in is disabled and acknowledged.
CREATE TABLE global_erasure (
    subject          text        PRIMARY KEY CHECK (length(subject) BETWEEN 1 AND 128),
    platform_pending boolean     NOT NULL DEFAULT false,
    platform_erased  boolean     NOT NULL DEFAULT false,
    purged_here      boolean     NOT NULL DEFAULT false,
    answer           text,
    created_at       timestamptz NOT NULL DEFAULT clock_timestamp()
);

-- Pseudonymous account ids of the erasures carried out here, kept so that they can be sent again after platform_db is
-- restored from a backup (platform-core README, "Restore"). An operator marks rows with replay = true.
CREATE TABLE global_erasure_log (
    subject   text        PRIMARY KEY CHECK (length(subject) BETWEEN 1 AND 128),
    erased_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    replay    boolean     NOT NULL DEFAULT false
);
CREATE INDEX idx_global_erasure_log_replay ON global_erasure_log (subject) WHERE replay;

-- Projections of the platform streams. The domain tables stay the source of truth until a cutover.
CREATE TABLE global_city (
    id        uuid    PRIMARY KEY,
    slug      text    NOT NULL,
    name_ru   text    NOT NULL,
    name_kk   text    NOT NULL,
    name_en   text    NOT NULL,
    time_zone text    NOT NULL,
    active    boolean NOT NULL
);
CREATE TABLE global_company (
    id          uuid PRIMARY KEY,
    status      text NOT NULL,
    name        text,
    merged_into uuid,
    profiles    jsonb NOT NULL
);

-- Progress of the backfill, so that it resumes where it stopped.
CREATE TABLE global_backfill (
    kind     text    PRIMARY KEY,
    after_id text    NOT NULL DEFAULT '',
    sent     bigint  NOT NULL DEFAULT 0,
    done     boolean NOT NULL DEFAULT false
);

-- The last finished comparison with the platform of each kind: counts and a checksum of the local rows, no data.
CREATE TABLE global_reconciliation (
    kind        text        PRIMARY KEY,
    local_count bigint      NOT NULL,
    checksum    text        NOT NULL,
    missing     bigint      NOT NULL,
    different   bigint      NOT NULL,
    extra       bigint      NOT NULL,
    erased      bigint      NOT NULL,
    checked_at  timestamptz NOT NULL DEFAULT clock_timestamp()
);

-- The functions run with the owner's rights, so that reading them needs no grant while everything is off. With the
-- tables empty every one of them answers "allowed".
-- The audience is CLIENT, PRO or BUSINESS: what was withdrawn or limited for one never applies to another.
CREATE FUNCTION home_consent_allowed(p_subject text, p_audience text, p_channel text) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
    SELECT NOT EXISTS (SELECT 1 FROM public.global_restriction r WHERE r.subject = p_subject AND r.kind = 'marketing'
        AND r.scope = p_audience AND r.name = p_channel)
$$;

-- Marketing is held back while the person's deletion is pending, here or on the platform. Asked only while the
-- identity switch is on.
CREATE FUNCTION home_marketing_held(p_subject text) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
    SELECT EXISTS (SELECT 1 FROM public.account_deletion_request d WHERE d.subject = p_subject AND d.status = 'pending')
        OR EXISTS (SELECT 1 FROM public.global_erasure e WHERE e.subject = p_subject)
$$;

-- The strictest weekly cap the platform published; 7 is the highest this service stores.
CREATE FUNCTION home_marketing_cap(p_subject text, p_audience text) RETURNS integer
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
    SELECT coalesce(min(value), 7) FROM public.global_restriction
    WHERE subject = p_subject AND kind = 'limit' AND scope = p_audience
$$;

-- The quiet window the platform published, in minutes after local midnight; no row when it published none. It is applied
-- beside the person's own window, never instead of it.
CREATE FUNCTION home_marketing_quiet(p_subject text, p_audience text)
RETURNS TABLE (start_minute integer, end_minute integer)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
    SELECT s.value, e.value FROM public.global_restriction s
    JOIN public.global_restriction e ON e.subject = s.subject AND e.kind = 'quiet' AND e.scope = s.scope
        AND e.name = 'quietEndMinute'
    WHERE s.subject = p_subject AND s.kind = 'quiet' AND s.scope = p_audience AND s.name = 'quietStartMinute'
$$;

CREATE FUNCTION home_notification_allowed(p_subject text, p_app text, p_setting text) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
    SELECT NOT EXISTS (SELECT 1 FROM public.global_restriction WHERE subject = p_subject AND kind = 'notification'
        AND scope = p_app AND name = p_setting)
$$;

-- The person allowed it again here: a newer act than the published restriction.
CREATE FUNCTION home_restriction_lift(p_subject text, p_kind text, p_scope text, p_name text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
BEGIN
    PERFORM public.home_replica_require_service();
    DELETE FROM public.global_restriction
    WHERE subject = p_subject AND kind = p_kind AND scope = p_scope AND name = p_name;
END $$;

-- As V120: the catalog is extended rather than restated. Every table here belongs to the database that holds it.
ALTER FUNCTION city_move_catalog() RENAME TO city_move_catalog_before_global_identity;
CREATE FUNCTION city_move_catalog()
RETURNS TABLE (table_name text, placement text, via_column text, via_table text, key_columns text)
LANGUAGE sql IMMUTABLE AS $$
    SELECT * FROM public.city_move_catalog_before_global_identity()
    UNION ALL
    VALUES ('global_restriction', 'local', NULL::text, NULL::text, NULL::text),
           ('global_erasure', 'local', NULL, NULL, NULL),
           ('global_erasure_log', 'local', NULL, NULL, NULL),
           ('global_city', 'local', NULL, NULL, NULL),
           ('global_company', 'local', NULL, NULL, NULL),
           ('global_backfill', 'local', NULL, NULL, NULL),
           ('global_reconciliation', 'local', NULL, NULL, NULL)
$$;
