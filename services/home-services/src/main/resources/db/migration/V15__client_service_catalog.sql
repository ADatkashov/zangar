ALTER TABLE service_category
    ADD COLUMN slug text NOT NULL UNIQUE DEFAULT gen_random_uuid()::text,
    ADD COLUMN description_ru text NOT NULL DEFAULT '',
    ADD COLUMN description_kk text NOT NULL DEFAULT '',
    ADD COLUMN description_en text NOT NULL DEFAULT '',
    ADD COLUMN catalog_order integer,
    ADD COLUMN catalog_title_ru text,
    ADD COLUMN image_key text CHECK (length(image_key) <= 200);

UPDATE service_category c
SET slug = data.icon, catalog_order = data.position, description_ru = data.ru,
    description_kk = data.kk, description_en = data.en
FROM (VALUES
    ('plumbing', 10, 'Установка, замена и ремонт сантехники', 'Сантехниканы орнату, ауыстыру және жөндеу', 'Plumbing installation, replacement and repair'),
    ('electrical', 20, 'Монтаж, ремонт и замена электрики', 'Электр жабдығын орнату, жөндеу және ауыстыру', 'Electrical installation, repair and replacement'),
    ('repair', 30, 'Отделочные и ремонтные работы', 'Әрлеу және жөндеу жұмыстары', 'Finishing and repair work'),
    ('cleaning', 40, 'Уборка квартир, домов и офисов', 'Пәтерлерді, үйлерді және кеңселерді тазалау', 'Cleaning for apartments, houses and offices'),
    ('climate', 50, 'Установка и обслуживание кондиционеров', 'Кондиционерлерді орнату және оларға қызмет көрсету', 'Air conditioner installation and maintenance'),
    ('furniture', 60, 'Сборка и установка мебели', 'Жиһазды құрастыру және орнату', 'Furniture assembly and installation'),
    ('appliances', 70, 'Установка и ремонт бытовой техники', 'Тұрмыстық техниканы орнату және жөндеу', 'Appliance installation and repair'),
    ('handyman', 80, 'Мелкий ремонт и помощь по дому', 'Ұсақ жөндеу және үй шаруасына көмек', 'Minor repairs and help around the home'),
    ('other', 90, 'Другие услуги для дома', 'Үйге арналған басқа қызметтер', 'Other services for the home')
) AS data(icon, position, ru, kk, en)
WHERE c.icon_key = data.icon;

UPDATE service_category SET catalog_title_ru = 'Климат' WHERE icon_key = 'climate';

-- Existing reviews are private. Only reviews explicitly published may contribute to a public aggregate.
ALTER TABLE review ADD COLUMN published boolean NOT NULL DEFAULT false;

CREATE INDEX idx_offer_active_city_category ON service_offer (city, category_id)
    WHERE active AND category_id IS NOT NULL;
