-- Server-driven verticals of the super app: which business directions the client app offers in a city, in which order and under
-- which names. Expand-only. Only the two directions the app knows are seeded; Beauty stays off until it is deployed.
CREATE TABLE vertical (
    code        text        PRIMARY KEY CHECK (code ~ '^[a-z][a-z_]{1,39}$'),
    enabled     boolean     NOT NULL,
    sort_order  integer     NOT NULL CHECK (sort_order BETWEEN 0 AND 1000),
    title_ru    text        NOT NULL CHECK (char_length(btrim(title_ru)) BETWEEN 1 AND 60),
    title_kk    text        NOT NULL CHECK (char_length(btrim(title_kk)) BETWEEN 1 AND 60),
    title_en    text        NOT NULL CHECK (char_length(btrim(title_en)) BETWEEN 1 AND 60),
    subtitle_ru text        NOT NULL CHECK (char_length(btrim(subtitle_ru)) BETWEEN 1 AND 120),
    subtitle_kk text        NOT NULL CHECK (char_length(btrim(subtitle_kk)) BETWEEN 1 AND 120),
    subtitle_en text        NOT NULL CHECK (char_length(btrim(subtitle_en)) BETWEEN 1 AND 120),
    icon        text        NOT NULL CHECK (icon ~ '^[a-z][a-z0-9_]{0,39}$'),
    updated_at  timestamptz NOT NULL DEFAULT current_timestamp,
    updated_by  text        CHECK (updated_by IS NULL OR length(updated_by) <= 128)
);
-- No row for a vertical means it is offered in every city.
CREATE TABLE vertical_city (
    code text NOT NULL REFERENCES vertical (code),
    city text NOT NULL REFERENCES city (slug),
    PRIMARY KEY (code, city)
);
INSERT INTO vertical (code, enabled, sort_order, title_ru, title_kk, title_en, subtitle_ru, subtitle_kk, subtitle_en, icon) VALUES
    ('home_services', true, 10, 'Услуги для дома', 'Үй қызметтері', 'Home services',
     'Мастера для ремонта и ухода за домом', 'Үйді жөндеу мен күтуге арналған шеберлер', 'Professionals for home repair and care', 'home_repair'),
    ('beauty', false, 20, 'Красота', 'Сұлулық', 'Beauty',
     'Салоны и специалисты красоты', 'Салондар мен сұлулық мамандары', 'Salons and beauty specialists', 'spa');
