-- CatalogRepository.count + search with a text filter, first page.
SELECT count(*) FROM service_offer o JOIN partner p ON p.id = o.partner_id LEFT JOIN service_category c ON c.id = o.category_id WHERE o.active AND p.active AND o.suspended_at IS NULL AND p.suspended_at IS NULL
  AND o.city = 'almaty'
  AND (CAST(NULL AS uuid) IS NULL OR o.category_id = NULL)
  AND (o.category_id IS NULL OR c.active)
  AND ('маникюр' = '' OR strpos(lower(concat_ws(' ', o.title_ru, o.title_kk, o.title_en,
        o.description_ru, o.description_kk, o.description_en, p.name)), lower('маникюр')) > 0);
SELECT o.id, o.partner_id, p.name AS partner_name, o.city, p.address_text, p.latitude, p.longitude,
o.category_id, c.code AS category_code,
o.title_ru, o.title_kk, o.title_en, o.description_ru, o.description_kk, o.description_en,
o.price_type, o.price_from_tenge, o.currency, o.duration_minutes, o.buffer_minutes, o.active,
o.suspended_at IS NOT NULL AS suspended,
(SELECT g.image_key FROM service_offer_image g WHERE g.offer_id = o.id AND g.available
ORDER BY g.sort_order, g.id LIMIT 1) AS image_key FROM service_offer o JOIN partner p ON p.id = o.partner_id LEFT JOIN service_category c ON c.id = o.category_id WHERE o.active AND p.active AND o.suspended_at IS NULL AND p.suspended_at IS NULL
  AND o.city = 'almaty'
  AND (CAST(NULL AS uuid) IS NULL OR o.category_id = NULL)
  AND (o.category_id IS NULL OR c.active)
  AND ('маникюр' = '' OR strpos(lower(concat_ws(' ', o.title_ru, o.title_kk, o.title_en,
        o.description_ru, o.description_kk, o.description_en, p.name)), lower('маникюр')) > 0) ORDER BY p.name, o.title_ru, o.id LIMIT 20 OFFSET 0;
