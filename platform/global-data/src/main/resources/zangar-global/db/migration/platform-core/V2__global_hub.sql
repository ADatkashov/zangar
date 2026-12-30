-- Platform side of the global data channel (ADR-025), in the platform-core schema of platform_db.

-- Exactly-once application of domain events. Holds identifiers and a digest, never a payload.
CREATE TABLE global_inbox (
    source       text        NOT NULL,
    event_id     uuid        NOT NULL,
    payload_hash text        NOT NULL,
    received_at  timestamptz NOT NULL DEFAULT current_timestamp,
    PRIMARY KEY (source, event_id)
);
CREATE INDEX idx_global_inbox_received ON global_inbox (received_at);

-- Highest version accepted per source for state-carrying events.
CREATE TABLE global_source_version (
    source         text   NOT NULL,
    aggregate_type text   NOT NULL,
    aggregate_id   text   NOT NULL,
    version        bigint NOT NULL,
    PRIMARY KEY (source, aggregate_type, aggregate_id)
);

CREATE TABLE global_stream (
    stream text   PRIMARY KEY,
    -- Changed by the operator after platform_db is restored from a backup: consumers then resynchronise.
    epoch  uuid   NOT NULL DEFAULT gen_random_uuid(),
    head   bigint NOT NULL DEFAULT 0
);

-- Current state of every published aggregate: both the change feed (ordered by position) and the snapshot.
-- A deleted aggregate stays as an empty tombstone, so erasure reaches every consumer.
CREATE TABLE global_state (
    stream         text        NOT NULL REFERENCES global_stream,
    aggregate_type text        NOT NULL,
    aggregate_id   text        NOT NULL,
    position       bigint      NOT NULL,
    version        bigint      NOT NULL,
    event_id       uuid        NOT NULL,
    event_type     text        NOT NULL,
    schema_version integer     NOT NULL,
    city_id        uuid,
    deleted        boolean     NOT NULL,
    occurred_at    timestamptz NOT NULL,
    payload        jsonb       NOT NULL CHECK (NOT deleted OR payload = '{}'::jsonb),
    PRIMARY KEY (stream, aggregate_type, aggregate_id),
    UNIQUE (stream, position)
);
