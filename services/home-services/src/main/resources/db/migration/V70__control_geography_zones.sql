-- Control geography: districts, service zones (polygons) and the categories served per zone (slots 099-101). Expand-only.
CREATE TABLE geo_district (
    id         uuid PRIMARY KEY,
    city_slug  text        NOT NULL REFERENCES city (slug),
    name_ru    text        NOT NULL CHECK (char_length(btrim(name_ru)) BETWEEN 1 AND 80),
    name_kk    text        NOT NULL CHECK (char_length(btrim(name_kk)) BETWEEN 1 AND 80),
    name_en    text        NOT NULL CHECK (char_length(btrim(name_en)) BETWEEN 1 AND 80),
    active     boolean     NOT NULL DEFAULT true,
    created_at timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE UNIQUE INDEX geo_district_name ON geo_district (city_slug, lower(name_ru));

-- polygon: JSON array of [latitude, longitude] vertices (3..200), validated and measured by the service.
CREATE TABLE geo_zone (
    id             uuid PRIMARY KEY,
    city_slug      text          NOT NULL REFERENCES city (slug),
    name           text          NOT NULL CHECK (char_length(btrim(name)) BETWEEN 1 AND 80),
    color          text          NOT NULL DEFAULT '#8B5CF6' CHECK (color ~ '^#[0-9A-Fa-f]{6}$'),
    active         boolean       NOT NULL DEFAULT true,
    all_categories boolean       NOT NULL DEFAULT true,
    polygon        jsonb         NOT NULL CHECK (jsonb_typeof(polygon) = 'array'),
    area_km2       numeric(10,2) NOT NULL CHECK (area_km2 > 0),
    created_at     timestamptz   NOT NULL DEFAULT current_timestamp,
    updated_at     timestamptz   NOT NULL DEFAULT current_timestamp
);
CREATE UNIQUE INDEX geo_zone_name ON geo_zone (city_slug, lower(name));

CREATE TABLE geo_zone_district (
    zone_id     uuid    NOT NULL REFERENCES geo_zone (id),
    district_id uuid    NOT NULL REFERENCES geo_district (id),
    partial     boolean NOT NULL DEFAULT false,
    PRIMARY KEY (zone_id, district_id)
);

CREATE TABLE geo_zone_category (
    zone_id     uuid NOT NULL REFERENCES geo_zone (id),
    category_id uuid NOT NULL REFERENCES service_category (id),
    PRIMARY KEY (zone_id, category_id)
);
