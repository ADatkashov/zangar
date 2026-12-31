-- ADR-025: the domain side of the global data channel, used only when zangar.global.enabled. The statements below are
-- those of platform/global-data (zangar-global/db/migration/domain/V1__global_domain.sql), kept in this service's own
-- history so that every tool that migrates this database, shards included, creates them; tests/test_global_channel.py
-- keeps the two equal. Expand-only.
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

-- The city-move catalog is extended rather than restated, so that a list added by another migration stays as it is.
-- A later migration that redefines city_move_catalog() in full must list these tables too (CityMoveTest fails if not).
-- Like event_outbox they belong to the shard: its outbox is sent from where it was written.
ALTER FUNCTION city_move_catalog() RENAME TO city_move_catalog_before_global_channel;
CREATE FUNCTION city_move_catalog()
RETURNS TABLE (table_name text, placement text, via_column text, via_table text, key_columns text)
LANGUAGE sql IMMUTABLE AS $$
    SELECT * FROM public.city_move_catalog_before_global_channel()
    UNION ALL
    VALUES ('global_outbox', 'local', NULL::text, NULL::text, NULL::text),
           ('global_aggregate_version', 'local', NULL, NULL, NULL),
           ('global_projection', 'local', NULL, NULL, NULL),
           ('global_cursor', 'local', NULL, NULL, NULL)
$$;
