-- More pickable cities for the Client city selector (photo-grid reference): localized names and coarse geo boxes
-- (same convention as V18: an order address must lie inside its city's box; boxes are generous metro areas).

INSERT INTO city (slug, name_ru, name_kk, name_en, center_lat, center_lon, south, west, north, east) VALUES
    ('astana', 'Астана', 'Астана', 'Astana', 51.1694, 71.4491, 50.95, 71.15, 51.42, 71.75),
    ('shymkent', 'Шымкент', 'Шымкент', 'Shymkent', 42.3417, 69.5901, 42.12, 69.32, 42.58, 69.88),
    ('aktobe', 'Актобе', 'Ақтөбе', 'Aktobe', 50.2889, 57.1671, 50.08, 56.88, 50.50, 57.48),
    ('karaganda', 'Караганда', 'Қарағанды', 'Karaganda', 49.8028, 73.0851, 49.58, 72.82, 50.02, 73.38),
    ('pavlodar', 'Павлодар', 'Павлодар', 'Pavlodar', 52.2871, 76.9533, 52.02, 76.65, 52.52, 77.28);
