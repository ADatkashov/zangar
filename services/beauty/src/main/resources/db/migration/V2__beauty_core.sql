-- Beauty core: salon tenants, masters, categories, bookable services and salon working schedules.
-- Tenant = partner. Membership is this service's own data; the token never carries a tenant.

CREATE TABLE partner (
    id           uuid PRIMARY KEY,
    name         text        NOT NULL CHECK (length(btrim(name)) BETWEEN 1 AND 120),
    city         text        NOT NULL CHECK (city ~ '^[a-z][a-z-]{1,39}$'),
    address_text text        CHECK (address_text IS NULL OR length(address_text) BETWEEN 1 AND 240),
    latitude     numeric(9,6) CHECK (latitude BETWEEN -90 AND 90),
    longitude    numeric(9,6) CHECK (longitude BETWEEN -180 AND 180),
    timezone     text        NOT NULL DEFAULT 'Asia/Almaty' CHECK (length(timezone) BETWEEN 1 AND 64),
    active       boolean     NOT NULL DEFAULT true,
    created_at   timestamptz NOT NULL DEFAULT current_timestamp,
    updated_at   timestamptz NOT NULL DEFAULT current_timestamp,
    CHECK ((latitude IS NULL AND longitude IS NULL) OR (latitude IS NOT NULL AND longitude IS NOT NULL))
);
CREATE INDEX idx_partner_city_active ON partner (city) WHERE active;

CREATE TABLE partner_member (
    subject    text PRIMARY KEY CHECK (length(subject) BETWEEN 1 AND 128),
    partner_id uuid NOT NULL REFERENCES partner (id),
    created_at timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE INDEX idx_partner_member_partner ON partner_member (partner_id);

CREATE TABLE specialist (
    id         uuid PRIMARY KEY,
    partner_id uuid        NOT NULL REFERENCES partner (id),
    subject    text        UNIQUE CHECK (subject IS NULL OR length(subject) BETWEEN 1 AND 128),
    name       text        NOT NULL CHECK (length(btrim(name)) BETWEEN 1 AND 120),
    active     boolean     NOT NULL DEFAULT true,
    available  boolean     NOT NULL DEFAULT true,
    verified   boolean     NOT NULL DEFAULT false,
    restricted boolean     NOT NULL DEFAULT false,
    created_at timestamptz NOT NULL DEFAULT current_timestamp,
    updated_at timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE INDEX idx_specialist_partner ON specialist (partner_id) WHERE active;

CREATE TABLE service_category (
    id         uuid PRIMARY KEY,
    code       text        NOT NULL UNIQUE CHECK (code ~ '^[a-z][a-z_]{1,39}$'),
    title_ru   text        NOT NULL CHECK (char_length(btrim(title_ru)) BETWEEN 1 AND 60),
    title_kk   text        NOT NULL CHECK (char_length(btrim(title_kk)) BETWEEN 1 AND 60),
    title_en   text        NOT NULL CHECK (char_length(btrim(title_en)) BETWEEN 1 AND 60),
    sort_order integer     NOT NULL DEFAULT 100,
    active     boolean     NOT NULL DEFAULT true,
    created_at timestamptz NOT NULL DEFAULT current_timestamp
);

INSERT INTO service_category (id, code, title_ru, title_kk, title_en, sort_order) VALUES
  ('00000000-0000-4000-8000-000000000101', 'barber',        'Барбершоп',          'Барбершоп',          'Barbershop',       10),
  ('00000000-0000-4000-8000-000000000102', 'hair',          'Стрижки и укладки',  'Шаш қию және сәндеу', 'Haircuts & styling', 20),
  ('00000000-0000-4000-8000-000000000103', 'coloring',      'Окрашивание',        'Бояу',               'Coloring',         30),
  ('00000000-0000-4000-8000-000000000104', 'nails',         'Ногти',              'Тырнақ',             'Nails',            40),
  ('00000000-0000-4000-8000-000000000105', 'brows_lashes',  'Брови и ресницы',    'Қас және кірпік',    'Brows & lashes',   50),
  ('00000000-0000-4000-8000-000000000106', 'facial',        'Лицо и уход',        'Бет және күтім',     'Facial & skincare', 60),
  ('00000000-0000-4000-8000-000000000107', 'makeup',        'Макияж',             'Макияж',             'Makeup',           70),
  ('00000000-0000-4000-8000-000000000108', 'massage_body',  'Массаж и тело',      'Массаж және дене',   'Massage & body',   80);

CREATE TABLE partner_schedule (
    partner_id uuid     NOT NULL REFERENCES partner (id),
    weekday    smallint NOT NULL CHECK (weekday BETWEEN 1 AND 7),
    start_time time     NOT NULL,
    end_time   time     NOT NULL,
    PRIMARY KEY (partner_id, weekday),
    CHECK (end_time > start_time)
);

CREATE TABLE service_offer (
    id                 uuid PRIMARY KEY,
    partner_id         uuid        NOT NULL REFERENCES partner (id),
    category_id        uuid        REFERENCES service_category (id),
    city               text        NOT NULL CHECK (city ~ '^[a-z][a-z-]{1,39}$'),
    title_ru           text        NOT NULL CHECK (length(btrim(title_ru)) BETWEEN 1 AND 120),
    title_kk           text        CHECK (title_kk IS NULL OR length(btrim(title_kk)) BETWEEN 1 AND 120),
    title_en           text        CHECK (title_en IS NULL OR length(btrim(title_en)) BETWEEN 1 AND 120),
    description_ru     text        CHECK (description_ru IS NULL OR length(description_ru) <= 500),
    description_kk     text        CHECK (description_kk IS NULL OR length(description_kk) <= 500),
    description_en     text        CHECK (description_en IS NULL OR length(description_en) <= 500),
    price_type         text        NOT NULL CHECK (price_type IN ('fixed', 'from')),
    price_from_tenge   integer     NOT NULL CHECK (price_from_tenge >= 0),
    currency           char(3)     NOT NULL DEFAULT 'KZT' CHECK (currency = 'KZT'),
    duration_minutes   integer     NOT NULL CHECK (duration_minutes BETWEEN 5 AND 480),
    buffer_minutes     integer     NOT NULL DEFAULT 0 CHECK (buffer_minutes BETWEEN 0 AND 60),
    active             boolean     NOT NULL DEFAULT true,
    created_at         timestamptz NOT NULL DEFAULT current_timestamp,
    updated_at         timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE INDEX idx_service_offer_catalog ON service_offer (city, category_id, created_at, id) WHERE active;
CREATE INDEX idx_service_offer_partner ON service_offer (partner_id, updated_at DESC, id);
