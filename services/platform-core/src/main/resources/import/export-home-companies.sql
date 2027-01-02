-- Read-only export of home partners for POST /api/v1/control/company-imports. The file holds Identity subjects and
-- company names: treat it as personal data and delete it after the import.
-- psql -At -v after=00000000-0000-0000-0000-000000000000 -f export-home-companies.sql
-- At most 1000 rows per file; pass the last id as -v after for the next one.
WITH rows AS (
    SELECT p.id, coalesce(nullif(btrim(p.trade_name), ''), p.name) AS name, p.city, true AS active,
           coalesce((SELECT array_agg(m.subject ORDER BY m.subject COLLATE "C") FROM public.partner_member m
                     WHERE m.partner_id = p.id), '{}') AS members
    FROM public.partner p WHERE p.id > :'after' ORDER BY p.id LIMIT 1000)
SELECT json_build_object(
    'source', 'home',
    'count', count(*),
    'checksum', encode(sha256(convert_to(coalesce(string_agg(concat_ws(chr(31), id::text, coalesce(city, ''),
        active::text, name, array_to_string(members, ',')) || chr(10), '' ORDER BY id::text COLLATE "C"), ''),
        'UTF8')), 'hex'),
    'rows', coalesce(json_agg(json_build_object('id', id, 'name', name, 'citySlug', city, 'active', active,
        'members', members) ORDER BY id), '[]'))
FROM rows;
