-- Global platform database: geography, business domains, shard registry and routing.
-- City slugs and every other value are data; nothing here seeds them.

CREATE TABLE country (
    id     uuid PRIMARY KEY,
    code   text NOT NULL UNIQUE CHECK (code ~ '^[A-Z]{2}$'),
    name   text NOT NULL
);
CREATE TABLE region (
    id         uuid PRIMARY KEY,
    country_id uuid NOT NULL REFERENCES country (id),
    code       text NOT NULL,
    name       text NOT NULL,
    UNIQUE (country_id, code)
);
CREATE TABLE city (
    id        uuid PRIMARY KEY,
    region_id uuid    NOT NULL REFERENCES region (id),
    slug      text    NOT NULL UNIQUE CHECK (slug ~ '^[a-z][a-z-]{1,39}$'),
    name      text    NOT NULL,
    active    boolean NOT NULL DEFAULT true
);

CREATE TABLE business_domain (
    code text PRIMARY KEY CHECK (code ~ '^[a-z][a-z0-9_]{1,30}$'),
    name text NOT NULL
);
CREATE TABLE domain_database (
    id          uuid PRIMARY KEY,
    domain_code text NOT NULL REFERENCES business_domain (code),
    name        text NOT NULL,
    UNIQUE (domain_code, name),
    UNIQUE (id, domain_code)
);
CREATE TABLE physical_shard (
    id                  uuid PRIMARY KEY,
    domain_database_id  uuid    NOT NULL,
    domain_code         text    NOT NULL,
    code                text    NOT NULL UNIQUE,
    -- No credentials in the URL: only references to secrets are stored.
    jdbc_url            text    NOT NULL UNIQUE CHECK (jdbc_url LIKE 'jdbc:postgresql://%'
                                    AND jdbc_url !~* '(password=|user=|@)'),
    username_secret_ref text    NOT NULL CHECK (username_secret_ref ~ '^[a-z]+:[A-Za-z0-9_./-]+$'),
    password_secret_ref text    NOT NULL CHECK (password_secret_ref ~ '^[a-z]+:[A-Za-z0-9_./-]+$'),
    pool_max_size       integer NOT NULL DEFAULT 5 CHECK (pool_max_size BETWEEN 1 AND 100),
    state               text    NOT NULL DEFAULT 'ACTIVE' CHECK (state IN
        ('ACTIVE', 'READ_ONLY', 'DRAINING', 'MIGRATING', 'MAINTENANCE', 'UNAVAILABLE', 'DISABLED')),
    FOREIGN KEY (domain_database_id, domain_code) REFERENCES domain_database (id, domain_code),
    UNIQUE (id, domain_code)
);
CREATE TABLE logical_shard (
    id                uuid PRIMARY KEY,
    domain_code       text NOT NULL,
    code              text NOT NULL,
    physical_shard_id uuid NOT NULL,
    FOREIGN KEY (physical_shard_id, domain_code) REFERENCES physical_shard (id, domain_code),
    UNIQUE (domain_code, code),
    UNIQUE (id, domain_code)
);

-- The primary key guarantees exactly one current route per (domain, city).
CREATE TABLE domain_city_route (
    domain_code      text        NOT NULL,
    city_id          uuid        NOT NULL REFERENCES city (id),
    logical_shard_id uuid        NOT NULL,
    routing_version  bigint      NOT NULL DEFAULT 1,
    state            text        NOT NULL DEFAULT 'ACTIVE' CHECK (state IN
        ('ACTIVE', 'READ_ONLY', 'DRAINING', 'MIGRATING', 'MAINTENANCE', 'UNAVAILABLE', 'DISABLED')),
    updated_at       timestamptz NOT NULL DEFAULT current_timestamp,
    PRIMARY KEY (domain_code, city_id),
    FOREIGN KEY (logical_shard_id, domain_code) REFERENCES logical_shard (id, domain_code)
);
CREATE TABLE routing_history (
    id                bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    domain_code       text        NOT NULL,
    city_id           uuid        NOT NULL,
    routing_version   bigint      NOT NULL,
    logical_shard_id  uuid        NOT NULL,
    physical_shard_id uuid        NOT NULL,
    state             text        NOT NULL,
    changed_at        timestamptz NOT NULL DEFAULT current_timestamp,
    changed_by        text        NOT NULL DEFAULT current_user,
    UNIQUE (domain_code, city_id, routing_version)
);

CREATE TABLE shard_migration (
    id                uuid PRIMARY KEY,
    domain_code       text        NOT NULL REFERENCES business_domain (code),
    city_id           uuid        NOT NULL REFERENCES city (id),
    source_logical_id uuid        NOT NULL REFERENCES logical_shard (id),
    target_logical_id uuid        NOT NULL REFERENCES logical_shard (id),
    status            text        NOT NULL CHECK (status IN
        ('DRY_RUN', 'COPYING', 'FENCED', 'VERIFIED', 'SWITCHED', 'ROLLED_BACK', 'FAILED')),
    started_at        timestamptz NOT NULL DEFAULT current_timestamp,
    finished_at       timestamptz
);
-- FAILED means "not finished and needing rollback", so it keeps the city locked.
CREATE UNIQUE INDEX uq_shard_migration_active ON shard_migration (domain_code, city_id)
    WHERE status IN ('COPYING', 'FENCED', 'VERIFIED', 'FAILED');
CREATE TABLE shard_migration_event (
    id           bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    migration_id uuid        NOT NULL REFERENCES shard_migration (id),
    at           timestamptz NOT NULL DEFAULT current_timestamp,
    step         text        NOT NULL,
    detail       text        NOT NULL
);

CREATE TABLE shard_health (
    physical_shard_id uuid PRIMARY KEY REFERENCES physical_shard (id),
    healthy           boolean     NOT NULL,
    checked_at        timestamptz NOT NULL,
    detail            text
);
CREATE TABLE database_health (
    domain_database_id uuid PRIMARY KEY REFERENCES domain_database (id),
    healthy            boolean     NOT NULL,
    checked_at         timestamptz NOT NULL,
    detail             text
);

-- Monotonic version of everything a route snapshot contains.
CREATE TABLE registry_version (
    singleton boolean PRIMARY KEY DEFAULT true CHECK (singleton),
    version   bigint  NOT NULL
);
INSERT INTO registry_version (version) VALUES (1);

CREATE FUNCTION bump_registry_version() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    UPDATE registry_version SET version = version + 1;
    RETURN NULL;
END $$;
CREATE TRIGGER physical_shard_version AFTER INSERT OR UPDATE OR DELETE ON physical_shard
    FOR EACH STATEMENT EXECUTE FUNCTION bump_registry_version();
CREATE TRIGGER logical_shard_version AFTER INSERT OR UPDATE OR DELETE ON logical_shard
    FOR EACH STATEMENT EXECUTE FUNCTION bump_registry_version();
CREATE TRIGGER route_registry_version AFTER INSERT OR UPDATE ON domain_city_route
    FOR EACH STATEMENT EXECUTE FUNCTION bump_registry_version();

CREATE FUNCTION guard_route_change() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'routes are never deleted; set state DISABLED';
    END IF;
    IF TG_OP = 'INSERT' THEN
        NEW.routing_version := 1;
    ELSE
        IF NEW.domain_code <> OLD.domain_code OR NEW.city_id <> OLD.city_id THEN
            RAISE EXCEPTION 'route identity is immutable';
        END IF;
        NEW.routing_version := OLD.routing_version + 1;
    END IF;
    NEW.updated_at := current_timestamp;
    RETURN NEW;
END $$;
CREATE TRIGGER route_guard BEFORE INSERT OR UPDATE OR DELETE ON domain_city_route
    FOR EACH ROW EXECUTE FUNCTION guard_route_change();

CREATE FUNCTION record_route_history() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    INSERT INTO routing_history (domain_code, city_id, routing_version, logical_shard_id, physical_shard_id, state)
    SELECT NEW.domain_code, NEW.city_id, NEW.routing_version, NEW.logical_shard_id, l.physical_shard_id, NEW.state
    FROM logical_shard l WHERE l.id = NEW.logical_shard_id;
    RETURN NULL;
END $$;
CREATE TRIGGER route_history AFTER INSERT OR UPDATE ON domain_city_route
    FOR EACH ROW EXECUTE FUNCTION record_route_history();

CREATE FUNCTION append_only() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION '% is append-only', TG_TABLE_NAME;
END $$;
CREATE TRIGGER routing_history_append_only BEFORE UPDATE OR DELETE ON routing_history
    FOR EACH ROW EXECUTE FUNCTION append_only();

-- Re-pointing a logical shard would move data routes without a version bump.
CREATE FUNCTION guard_logical_shard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.physical_shard_id <> OLD.physical_shard_id OR NEW.domain_code <> OLD.domain_code THEN
        RAISE EXCEPTION 'a logical shard cannot be re-pointed; migrate cities to another logical shard';
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER logical_shard_guard BEFORE UPDATE ON logical_shard
    FOR EACH ROW EXECUTE FUNCTION guard_logical_shard();
