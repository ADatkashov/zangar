-- Service categories of the catalog (managed by Control). Expand-only. An offer may have no category (the catalog shows it under "all").
CREATE TABLE service_category (
    id         uuid PRIMARY KEY,
    title_ru   text    NOT NULL CHECK (char_length(btrim(title_ru)) BETWEEN 1 AND 60),
    title_kk   text    NOT NULL CHECK (char_length(btrim(title_kk)) BETWEEN 1 AND 60),
    title_en   text    NOT NULL CHECK (char_length(btrim(title_en)) BETWEEN 1 AND 60),
    sort_order integer NOT NULL DEFAULT 100,
    active     boolean NOT NULL DEFAULT true,
    created_at timestamptz NOT NULL DEFAULT current_timestamp
);
ALTER TABLE service_offer ADD COLUMN category_id uuid REFERENCES service_category (id);
CREATE INDEX idx_offer_category ON service_offer (category_id) WHERE category_id IS NOT NULL;

INSERT INTO service_category (id, title_ru, title_kk, title_en, sort_order) VALUES
  ('3f1c0001-0000-4000-8000-000000000001', 'Электрика',        'Электрика',          'Electrical', 10),
  ('3f1c0001-0000-4000-8000-000000000002', 'Сантехника',       'Сантехника',         'Plumbing',   20),
  ('3f1c0001-0000-4000-8000-000000000003', 'Уборка',           'Тазалау',            'Cleaning',   30),
  ('3f1c0001-0000-4000-8000-000000000004', 'Ремонт и отделка', 'Жөндеу және әрлеу',  'Repair',     40),
  ('3f1c0001-0000-4000-8000-000000000005', 'Бытовая техника',  'Тұрмыстық техника',  'Appliances', 50);
