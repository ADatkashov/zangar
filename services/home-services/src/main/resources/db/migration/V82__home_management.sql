-- Home screen management: block layout (common and per city), curated service collections, time-limited price offers and the
-- customer's recently viewed services. Expand-only. No demo content: the only rows are the default layout.

-- One row per block and scope. city NULL is the common layout; a city that has its own layout has all its rows.
CREATE TABLE home_section (
    city        text        REFERENCES city (slug),
    section_key text        NOT NULL CHECK (section_key IN
        ('banners', 'categories', 'popular', 'masters', 'seasonal', 'offers', 'recommended', 'recent', 'repeat', 'new')),
    enabled     boolean     NOT NULL DEFAULT true,
    position    integer     NOT NULL CHECK (position BETWEEN 1 AND 100),
    item_limit  integer     NOT NULL CHECK (item_limit BETWEEN 1 AND 20),
    starts_at   timestamptz,
    ends_at     timestamptz,
    updated_at  timestamptz NOT NULL DEFAULT current_timestamp,
    updated_by  text        CHECK (updated_by IS NULL OR length(updated_by) <= 128),
    CONSTRAINT home_section_window CHECK (starts_at IS NULL OR ends_at IS NULL OR ends_at > starts_at)
);
CREATE UNIQUE INDEX home_section_scope_uq ON home_section (coalesce(city, ''), section_key);
INSERT INTO home_section (section_key, position, item_limit) VALUES
    ('banners', 1, 10), ('categories', 2, 8), ('popular', 3, 4), ('masters', 4, 2), ('seasonal', 5, 2),
    ('offers', 6, 3), ('recommended', 7, 2), ('recent', 8, 2), ('repeat', 9, 1), ('new', 10, 2);

-- Curated service picks of the "seasonal" and "recommended" blocks.
CREATE TABLE home_collection (
    id         uuid        PRIMARY KEY,
    section    text        NOT NULL CHECK (section IN ('seasonal', 'recommended')),
    city       text        REFERENCES city (slug),
    title_ru   text        CHECK (char_length(btrim(title_ru)) BETWEEN 1 AND 60),
    title_kk   text        CHECK (char_length(btrim(title_kk)) BETWEEN 1 AND 60),
    title_en   text        CHECK (char_length(btrim(title_en)) BETWEEN 1 AND 60),
    active     boolean     NOT NULL DEFAULT true,
    starts_at  timestamptz,
    ends_at    timestamptz,
    sort_order integer     NOT NULL DEFAULT 100,
    created_at timestamptz NOT NULL DEFAULT current_timestamp,
    CONSTRAINT home_collection_window CHECK (starts_at IS NULL OR ends_at IS NULL OR ends_at > starts_at),
    CONSTRAINT home_collection_titles CHECK ((title_ru IS NULL) = (title_kk IS NULL) AND (title_ru IS NULL) = (title_en IS NULL))
);
CREATE TABLE home_collection_item (
    collection_id uuid    NOT NULL REFERENCES home_collection (id),
    offer_id      uuid    NOT NULL REFERENCES service_offer (id),
    position      integer NOT NULL,
    PRIMARY KEY (collection_id, offer_id)
);

-- A special offer is a real price reduction of a fixed-price service for a period. The partner funds it, so the operator records how
-- the partner agreed. The server applies it to the price that is shown, booked and paid.
CREATE TABLE home_special_offer (
    id                uuid        PRIMARY KEY,
    offer_id          uuid        NOT NULL REFERENCES service_offer (id),
    percent           integer     NOT NULL CHECK (percent BETWEEN 1 AND 90),
    subtitle_ru       text        CHECK (char_length(btrim(subtitle_ru)) BETWEEN 1 AND 120),
    subtitle_kk       text        CHECK (char_length(btrim(subtitle_kk)) BETWEEN 1 AND 120),
    subtitle_en       text        CHECK (char_length(btrim(subtitle_en)) BETWEEN 1 AND 120),
    active            boolean     NOT NULL DEFAULT true,
    starts_at         timestamptz NOT NULL,
    ends_at           timestamptz NOT NULL,
    sort_order        integer     NOT NULL DEFAULT 100,
    partner_agreement text        NOT NULL CHECK (char_length(btrim(partner_agreement)) BETWEEN 1 AND 300),
    created_by        text        NOT NULL CHECK (length(created_by) BETWEEN 1 AND 128),
    created_at        timestamptz NOT NULL DEFAULT current_timestamp,
    updated_at        timestamptz NOT NULL DEFAULT current_timestamp,
    CONSTRAINT home_special_offer_window CHECK (ends_at > starts_at),
    CONSTRAINT home_special_offer_subtitles CHECK ((subtitle_ru IS NULL) = (subtitle_kk IS NULL) AND (subtitle_ru IS NULL) = (subtitle_en IS NULL))
);
CREATE INDEX idx_home_special_offer_service ON home_special_offer (offer_id) WHERE active;

CREATE FUNCTION offer_discount_percent(p_offer uuid, p_price_type text) RETURNS integer LANGUAGE sql STABLE AS $$
    SELECT CASE WHEN p_price_type = 'fixed' THEN (
        SELECT s.percent FROM home_special_offer s
        WHERE s.offer_id = p_offer AND s.active AND s.starts_at <= current_timestamp AND s.ends_at > current_timestamp
        ORDER BY s.percent DESC, s.id LIMIT 1) END
$$;
CREATE FUNCTION offer_price(p_offer uuid, p_price_type text, p_price integer) RETURNS integer LANGUAGE sql STABLE AS $$
    SELECT p_price - coalesce(round(p_price::numeric * offer_discount_percent(p_offer, p_price_type) / 100), 0)::integer
$$;

-- Recently viewed services of a signed-in customer (guests keep theirs on the phone).
CREATE TABLE user_service_view (
    subject   text        NOT NULL CHECK (length(subject) BETWEEN 1 AND 128),
    offer_id  uuid        NOT NULL REFERENCES service_offer (id),
    viewed_at timestamptz NOT NULL DEFAULT current_timestamp,
    PRIMARY KEY (subject, offer_id)
);
CREATE INDEX idx_user_service_view_recent ON user_service_view (subject, viewed_at DESC);

-- Masters a customer marked: they lead the "masters nearby" block of that customer.
CREATE TABLE user_favorite_master (
    subject       text        NOT NULL CHECK (length(subject) BETWEEN 1 AND 128),
    specialist_id uuid        NOT NULL REFERENCES specialist (id),
    created_at    timestamptz NOT NULL DEFAULT current_timestamp,
    PRIMARY KEY (subject, specialist_id)
);

-- Home reads: newest services of a city, demand of a service in a period, a customer's completed orders.
CREATE INDEX idx_service_offer_city_new ON service_offer (city, created_at DESC) WHERE active;
CREATE INDEX idx_booking_offer_created ON booking_request (offer_id, created_at) WHERE status NOT IN ('declined', 'cancelled');
CREATE INDEX idx_booking_consumer_completed ON booking_request (consumer_subject, slot_start DESC) WHERE status = 'completed';
