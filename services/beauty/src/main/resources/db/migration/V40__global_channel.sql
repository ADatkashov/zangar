-- ADR-025: Beauty's side of the global data channel, used only when zangar.global.enabled. The first statements are
-- those of platform/global-data (zangar-global/db/migration/domain/V1__global_domain.sql), kept in this service's own
-- history so that every tool that migrates this database, shards included, creates them; tests/test_global_channel.py
-- keeps the two equal. The rest are Beauty's local projections and job state. Expand-only: no existing row changes.
SET LOCAL lock_timeout = '10s';

-- Events leaving this database. The payload is emptied once delivered, so it holds personal data only while pending.
CREATE TABLE global_outbox (
    seq             bigint      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    event_id        uuid        NOT NULL UNIQUE,
    source          text        NOT NULL,
    event_type      text        NOT NULL,
    schema_version  integer     NOT NULL,
    aggregate_type  text        NOT NULL,
    aggregate_id    text        NOT NULL,
    version         bigint      NOT NULL,
    city_id         uuid,
    deleted         boolean     NOT NULL DEFAULT false,
    occurred_at     timestamptz NOT NULL,
    payload         jsonb       NOT NULL,
    attempts        integer     NOT NULL DEFAULT 0,
    failures        integer     NOT NULL DEFAULT 0,
    next_attempt_at timestamptz NOT NULL DEFAULT current_timestamp,
    delivered_at    timestamptz,
    dead_at         timestamptz,
    last_error      text
);
CREATE INDEX idx_global_outbox_due ON global_outbox (next_attempt_at, seq)
    WHERE delivered_at IS NULL AND dead_at IS NULL;
CREATE INDEX idx_global_outbox_aggregate ON global_outbox (aggregate_type, aggregate_id);

CREATE TABLE global_aggregate_version (
    aggregate_type text   NOT NULL,
    aggregate_id   text   NOT NULL,
    version        bigint NOT NULL,
    PRIMARY KEY (aggregate_type, aggregate_id)
);

-- Which version of each replicated aggregate the local projection holds.
CREATE TABLE global_projection (
    stream         text    NOT NULL,
    aggregate_type text    NOT NULL,
    aggregate_id   text    NOT NULL,
    version        bigint  NOT NULL,
    deleted        boolean NOT NULL,
    generation     bigint  NOT NULL,
    PRIMARY KEY (stream, aggregate_type, aggregate_id)
);

CREATE TABLE global_cursor (
    stream     text    PRIMARY KEY,
    epoch      uuid,
    position   bigint  NOT NULL DEFAULT 0,
    generation bigint  NOT NULL DEFAULT 1,
    recovering boolean NOT NULL DEFAULT false
);

-- Projections of the platform streams (on the primary shard only when there are several). Beauty keeps of a person only
-- what it has to act on: muted applications, superseded installations and deletions it has to answer.
CREATE TABLE global_city (
    id        uuid    PRIMARY KEY,
    slug      text    NOT NULL UNIQUE,
    time_zone text    NOT NULL,
    active    boolean NOT NULL
);
CREATE TABLE global_push_restriction (
    subject text NOT NULL,
    app     text NOT NULL,
    PRIMARY KEY (subject, app)
);
CREATE TABLE global_device_suppression (
    app             text NOT NULL,
    installation_id uuid NOT NULL,
    PRIMARY KEY (app, installation_id)
);
CREATE TABLE global_erasure (
    subject    text        PRIMARY KEY,
    state      text        NOT NULL CHECK (state IN ('PENDING', 'ERASED')),
    -- The last answer sent for a pending deletion, so that it is sent again only when it changes.
    answer     text,
    updated_at timestamptz NOT NULL DEFAULT current_timestamp
);
-- Pseudonymous account ids of the erasures carried out here, kept so that they can be sent again after platform_db is
-- restored from a backup (platform-core README, "Restore"). An operator marks rows with replay = true.
CREATE TABLE global_erasure_log (
    subject   text        PRIMARY KEY,
    erased_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    replay    boolean     NOT NULL DEFAULT false
);
CREATE INDEX idx_global_erasure_log_replay ON global_erasure_log (subject) WHERE replay;
CREATE TABLE global_sync_state (
    stream    text        PRIMARY KEY,
    synced_at timestamptz NOT NULL
);
-- Resumable backfill of this database's current state into the outbox.
CREATE TABLE global_backfill (
    kind       text    PRIMARY KEY,
    generation integer NOT NULL,
    cursor_key text    NOT NULL DEFAULT '',
    processed  bigint  NOT NULL DEFAULT 0,
    done       boolean NOT NULL DEFAULT false
);

-- Removes what Beauty holds about a person the platform has erased. Visits, payments and append-only journals are
-- business records and stay under the pseudonymous account id; contact snapshots on visits are removed. Promo code
-- redemptions stay like payments (retention not decided yet); refused attempts (V25) are removed. Rows of a
-- city this shard has given away are left to the shard that owns them. SECURITY DEFINER: the runtime role keeps no
-- DELETE on these tables. Idempotent.
CREATE FUNCTION beauty_erase_subject(p_subject text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
    DELETE FROM notification_device WHERE subject = p_subject;
    DELETE FROM notification_preference WHERE subject = p_subject;
    DELETE FROM user_notification_state WHERE subject = p_subject;
    DELETE FROM specialist_invite_failure WHERE subject = p_subject;
    DELETE FROM beauty_promo_failure WHERE subject = p_subject;
    DELETE FROM consumer_favorite_salon WHERE consumer_subject = p_subject AND city_open(city_id);
    UPDATE appointment_request SET client_name = NULL, client_phone_masked = NULL, client_contact_source = NULL
        WHERE consumer_subject = p_subject AND client_contact_source IS NOT NULL AND city_erasable(city_id);
    DELETE FROM pro_role_grant WHERE subject = p_subject AND city_open(city_id);
    UPDATE specialist SET subject = NULL, updated_at = current_timestamp
        WHERE subject = p_subject AND city_open(city_id);
    DELETE FROM partner_member WHERE subject = p_subject AND city_open(city_id);
    DELETE FROM control_operator WHERE subject = p_subject;
    DELETE FROM global_push_restriction WHERE subject = p_subject;
    DELETE FROM global_aggregate_version WHERE aggregate_type = 'operator' AND aggregate_id = p_subject;
END $$;
REVOKE ALL ON FUNCTION beauty_erase_subject(text) FROM PUBLIC;

-- The city-move catalog is extended rather than restated, so that a list added by another migration stays as it is.
-- A later migration that redefines city_move_catalog() in full must list these tables too (CityMoveTest fails if not).
ALTER FUNCTION city_move_catalog() RENAME TO city_move_catalog_before_global_channel;
CREATE FUNCTION city_move_catalog()
RETURNS TABLE (table_name text, placement text, via_column text, via_table text, key_columns text)
LANGUAGE sql IMMUTABLE AS $$
    SELECT * FROM public.city_move_catalog_before_global_channel()
    UNION ALL
    SELECT name, 'local', NULL::text, NULL::text, NULL::text FROM unnest(ARRAY['global_outbox',
        'global_aggregate_version', 'global_projection', 'global_cursor', 'global_city', 'global_push_restriction',
        'global_device_suppression', 'global_erasure', 'global_erasure_log', 'global_sync_state',
        'global_backfill']) AS t(name)
$$;
