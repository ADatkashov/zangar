-- Domain side of the global data channel (ADR-025). Applied to a domain database with its own Flyway history table.
-- Not city-fenced on purpose: a global change must not be lost because a city is moving between shards.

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
