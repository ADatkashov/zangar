-- OfferCatalogRepository.activeOffers: public listing of a city (LIMIT 100), offer_price() per row.
SELECT id, title, summary, offer_price(id, price_type, price_from) AS price_from, currency, city, master_name, master_photo_url, rating, reviews, included, work_start, work_end, slot_minutes, active, category_id, archived_at, service_type, visit_fee, moderation_state,
  coalesce((SELECT i.image_key FROM service_offer_image i WHERE i.offer_id = service_offer.id AND i.available ORDER BY i.sort_order, i.id LIMIT 1), image_key) AS cover_key
FROM service_offer WHERE active AND moderation_state = 'approved' AND city = 'almaty' AND (CAST(NULL AS uuid) IS NULL OR category_id = NULL) ORDER BY created_at, id LIMIT 100;
