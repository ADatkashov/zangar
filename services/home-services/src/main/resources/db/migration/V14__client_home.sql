-- Client Home screen: user's city, banners, favourites, home categories, service images. Expand-only (no column is dropped or retyped).

-- Cities a user can pick. The city selector screen is a later task; the table makes the user's selected city real data today.
CREATE TABLE city (
    slug    text PRIMARY KEY CHECK (slug ~ '^[a-z][a-z-]{1,39}$'),
    name_ru text    NOT NULL,
    name_kk text    NOT NULL,
    name_en text    NOT NULL,
    active  boolean NOT NULL DEFAULT true
);
INSERT INTO city (slug, name_ru, name_kk, name_en) VALUES ('almaty', 'Алматы', 'Алматы', 'Almaty');

-- The user's selected city. No value = the default city (almaty). The profile row may not have a display name yet.
ALTER TABLE user_profile ADD COLUMN city text REFERENCES city (slug);
ALTER TABLE user_profile ALTER COLUMN display_name DROP NOT NULL;

-- Home categories: icon, whether the category is on the Home grid, its order there and the cities it is offered in (NULL = every city).
ALTER TABLE service_category ADD COLUMN icon_key text CHECK (icon_key ~ '^[a-z][a-z-]{1,29}$');
ALTER TABLE service_category ADD COLUMN show_on_home boolean NOT NULL DEFAULT false;
ALTER TABLE service_category ADD COLUMN home_order integer NOT NULL DEFAULT 100;
ALTER TABLE service_category ADD COLUMN cities text[];

UPDATE service_category SET title_ru = 'Сантехника', title_kk = 'Сантехника', title_en = 'Plumbing', icon_key = 'plumbing', show_on_home = true, home_order = 10
  WHERE id = '3f1c0001-0000-4000-8000-000000000002';
UPDATE service_category SET icon_key = 'electrical', show_on_home = true, home_order = 20 WHERE id = '3f1c0001-0000-4000-8000-000000000001';
UPDATE service_category SET title_ru = 'Ремонт', title_kk = 'Жөндеу', title_en = 'Repair', icon_key = 'repair', show_on_home = true, home_order = 30
  WHERE id = '3f1c0001-0000-4000-8000-000000000004';
UPDATE service_category SET icon_key = 'cleaning', show_on_home = true, home_order = 40 WHERE id = '3f1c0001-0000-4000-8000-000000000003';
UPDATE service_category SET icon_key = 'appliances' WHERE id = '3f1c0001-0000-4000-8000-000000000005';
INSERT INTO service_category (id, title_ru, title_kk, title_en, sort_order, icon_key, show_on_home, home_order) VALUES
  ('3f1c0001-0000-4000-8000-000000000006', 'Сборка мебели',            'Жиһаз құрастыру',         'Furniture assembly',      60, 'furniture', true, 50),
  ('3f1c0001-0000-4000-8000-000000000007', 'Мелкий ремонт',            'Ұсақ жөндеу',             'Small repairs',           70, 'handyman',  true, 60),
  ('3f1c0001-0000-4000-8000-000000000008', 'Климат (кондиционеры)',    'Климат (кондиционерлер)', 'Climate (air conditioners)', 80, 'climate',  true, 70),
  ('3f1c0001-0000-4000-8000-000000000009', 'Другие услуги',            'Басқа қызметтер',         'Other services',          90, 'other',     true, 80);

-- Service photo (object storage key, private bucket) and an editorial "featured" flag for the popular list.
ALTER TABLE service_offer ADD COLUMN image_key text CHECK (length(image_key) <= 200);
ALTER TABLE service_offer ADD COLUMN featured boolean NOT NULL DEFAULT false;

-- Banners of the Home carousel. Texts are localised; the image is an object storage key; the button action is typed.
CREATE TABLE home_banner (
    id            uuid PRIMARY KEY,
    title_ru      text    NOT NULL CHECK (char_length(btrim(title_ru)) BETWEEN 1 AND 120),
    title_kk      text    NOT NULL CHECK (char_length(btrim(title_kk)) BETWEEN 1 AND 120),
    title_en      text    NOT NULL CHECK (char_length(btrim(title_en)) BETWEEN 1 AND 120),
    subtitle_ru   text    NOT NULL CHECK (char_length(subtitle_ru) <= 240),
    subtitle_kk   text    NOT NULL CHECK (char_length(subtitle_kk) <= 240),
    subtitle_en   text    NOT NULL CHECK (char_length(subtitle_en) <= 240),
    cta_ru        text    NOT NULL CHECK (char_length(btrim(cta_ru)) BETWEEN 1 AND 40),
    cta_kk        text    NOT NULL CHECK (char_length(btrim(cta_kk)) BETWEEN 1 AND 40),
    cta_en        text    NOT NULL CHECK (char_length(btrim(cta_en)) BETWEEN 1 AND 40),
    image_key     text    CHECK (length(image_key) <= 200),
    action_type   text    NOT NULL CHECK (action_type IN ('catalog', 'category', 'service')),
    action_target uuid,
    sort_order    integer NOT NULL DEFAULT 100,
    active        boolean NOT NULL DEFAULT true,
    cities        text[],
    created_at    timestamptz NOT NULL DEFAULT current_timestamp,
    CHECK ((action_type = 'catalog') = (action_target IS NULL))
);
INSERT INTO home_banner (id, title_ru, title_kk, title_en, subtitle_ru, subtitle_kk, subtitle_en, cta_ru, cta_kk, cta_en, action_type, sort_order) VALUES
  ('3f1c0002-0000-4000-8000-000000000001', 'Домашние услуги для вашего дома', 'Үйіңізге арналған үй қызметтері', 'Home services for your home',
   'Проверенные мастера, гарантия и безопасная оплата', 'Тексерілген шеберлер, кепілдік және қауіпсіз төлем', 'Verified masters, warranty and safe payment',
   'Заказать услугу', 'Қызметке тапсырыс беру', 'Order a service', 'catalog', 10);

-- Favourite services of a user. Owner = token subject.
CREATE TABLE user_favorite (
    subject    text NOT NULL CHECK (length(subject) BETWEEN 1 AND 128),
    offer_id   uuid NOT NULL REFERENCES service_offer (id),
    created_at timestamptz NOT NULL DEFAULT current_timestamp,
    PRIMARY KEY (subject, offer_id)
);

-- Home "popular" ranks by live demand: count a service's requests without the partial live-slot index (it skips completed rows).
CREATE INDEX idx_booking_offer_status ON booking_request (offer_id, status);
