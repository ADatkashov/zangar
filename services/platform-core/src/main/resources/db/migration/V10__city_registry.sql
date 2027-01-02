-- Global City Registry (ADR-025). The directory of cities: names, regions, geography, time zones. The routing table
-- public.city of the shard registry is separate and untouched; both use the same UUID for a city.

-- Same expression as Home Services V89, Beauty V15 and registry V3: UUID v3 of 'zangar:city:<slug>'.
CREATE FUNCTION city_id_of(p_slug text) RETURNS uuid LANGUAGE sql IMMUTABLE STRICT PARALLEL SAFE AS $$
    SELECT (substr(h, 1, 12) || '3' || substr(h, 14, 3) || to_hex((('x' || substr(h, 17, 1))::bit(4)::integer & 3) | 8)
            || substr(h, 18))::uuid
    FROM (SELECT md5('zangar:city:' || p_slug) AS h) x
$$;

CREATE TABLE geo_region (
    id           uuid PRIMARY KEY,
    country_code text    NOT NULL CHECK (country_code ~ '^[A-Z]{2}$'),
    code         text    NOT NULL CHECK (code ~ '^[a-z][a-z0-9-]{1,39}$'),
    name_ru      text    NOT NULL CHECK (char_length(btrim(name_ru)) BETWEEN 1 AND 80),
    name_kk      text    NOT NULL CHECK (char_length(btrim(name_kk)) BETWEEN 1 AND 80),
    name_en      text    NOT NULL CHECK (char_length(btrim(name_en)) BETWEEN 1 AND 80),
    version      integer NOT NULL DEFAULT 1,
    UNIQUE (country_code, code)
);

CREATE TABLE geo_city (
    id         uuid PRIMARY KEY CHECK (id = city_id_of(slug)),
    slug       text        NOT NULL UNIQUE CHECK (slug ~ '^[a-z][a-z-]{1,39}$'),
    -- NULL until Control assigns it: domain cities have no region.
    region_id  uuid        REFERENCES geo_region (id),
    name_ru    text        NOT NULL CHECK (char_length(btrim(name_ru)) BETWEEN 1 AND 80),
    name_kk    text        NOT NULL CHECK (char_length(btrim(name_kk)) BETWEEN 1 AND 80),
    name_en    text        NOT NULL CHECK (char_length(btrim(name_en)) BETWEEN 1 AND 80),
    time_zone  text        NOT NULL CHECK (char_length(time_zone) BETWEEN 1 AND 64),
    center_lat numeric(9,6) CHECK (center_lat BETWEEN -90 AND 90),
    center_lon numeric(9,6) CHECK (center_lon BETWEEN -180 AND 180),
    south      numeric(9,6) CHECK (south BETWEEN -90 AND 90),
    west       numeric(9,6) CHECK (west BETWEEN -180 AND 180),
    north      numeric(9,6) CHECK (north BETWEEN -90 AND 90),
    east       numeric(9,6) CHECK (east BETWEEN -180 AND 180),
    active     boolean     NOT NULL,
    -- Set by the rollback of the import that created the city; consumers then hold no copy.
    withdrawn  boolean     NOT NULL DEFAULT false,
    -- An import never overwrites a city that Control has edited.
    managed_by text        NOT NULL CHECK (managed_by IN ('IMPORT', 'CONTROL')),
    version    integer     NOT NULL DEFAULT 1,
    updated_at timestamptz NOT NULL DEFAULT current_timestamp,
    CHECK ((center_lat IS NULL) = (center_lon IS NULL)),
    CHECK (num_nulls(south, west, north, east) IN (0, 4)),
    CHECK (south < north AND west < east)
);

CREATE FUNCTION geo_city_identity() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.id <> OLD.id OR NEW.slug <> OLD.slug THEN
        RAISE EXCEPTION 'city identity is immutable';
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER geo_city_identity BEFORE UPDATE ON geo_city FOR EACH ROW EXECUTE FUNCTION geo_city_identity();

CREATE TABLE city_import (
    id             uuid PRIMARY KEY,
    source         text        NOT NULL CHECK (source IN ('home', 'beauty')),
    row_count      integer     NOT NULL,
    checksum       text        NOT NULL,
    status         text        NOT NULL CHECK (status IN ('APPLIED', 'ROLLED_BACK')),
    created_by     text        NOT NULL,
    created_at     timestamptz NOT NULL DEFAULT current_timestamp,
    rolled_back_at timestamptz
);
CREATE TABLE city_import_item (
    import_id     uuid    NOT NULL REFERENCES city_import (id),
    city_id       uuid    NOT NULL REFERENCES geo_city (id),
    -- NULL: the import created the city.
    previous      jsonb,
    version_after integer NOT NULL,
    PRIMARY KEY (import_id, city_id)
);

-- Who changed the directory. Append-only; holds operator subjects and identifiers only.
CREATE TABLE city_audit (
    id         bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    actor      text        NOT NULL,
    action     text        NOT NULL,
    target_id  uuid        NOT NULL,
    version    integer,
    created_at timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE INDEX idx_city_audit_target ON city_audit (target_id, id);
CREATE FUNCTION city_audit_append_only() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'city_audit is append-only';
END $$;
CREATE TRIGGER city_audit_no_change BEFORE UPDATE OR DELETE ON city_audit
    FOR EACH ROW EXECUTE FUNCTION city_audit_append_only();
