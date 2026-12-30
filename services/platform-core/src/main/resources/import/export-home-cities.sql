-- Read-only export of the Home city directory for POST /api/v1/control/city-imports.
-- psql -At -v time_zone=Asia/Almaty -f export-home-cities.sql   (the domain has no time zones: the operator states it)
WITH rows AS (
    SELECT slug, name_ru, name_kk, name_en, active,
           round(center_lat::numeric, 6) AS lat, round(center_lon::numeric, 6) AS lon,
           round(south::numeric, 6) AS south, round(west::numeric, 6) AS west,
           round(north::numeric, 6) AS north, round(east::numeric, 6) AS east
    FROM public.city)
SELECT json_build_object(
    'source', 'home',
    'count', count(*),
    'checksum', encode(sha256(convert_to(coalesce(string_agg(concat_ws(chr(31), slug, name_ru, name_kk, name_en,
        active::text, :'time_zone', coalesce(lat::text, ''), coalesce(lon::text, ''), coalesce(south::text, ''),
        coalesce(west::text, ''), coalesce(north::text, ''), coalesce(east::text, '')) || chr(10), ''
        ORDER BY slug COLLATE "C"), ''), 'UTF8')), 'hex'),
    'rows', coalesce(json_agg(json_build_object('slug', slug, 'nameRu', name_ru, 'nameKk', name_kk,
        'nameEn', name_en, 'timeZone', :'time_zone', 'active', active,
        'center', CASE WHEN lat IS NOT NULL THEN json_build_object('lat', lat, 'lon', lon) END,
        'bounds', CASE WHEN south IS NOT NULL THEN json_build_object('south', south, 'west', west,
            'north', north, 'east', east) END) ORDER BY slug COLLATE "C"), '[]'))
FROM rows;
