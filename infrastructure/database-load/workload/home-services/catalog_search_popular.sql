-- CatalogBrowseRepository.services, sort=popular, no filters: count + first page (read-only transaction).
\set c random(1, :consumers)
BEGIN READ ONLY;
SELECT EXISTS (SELECT 1 FROM city WHERE slug = 'almaty' AND active);
SELECT count(*) FROM service_offer o LEFT JOIN service_category c ON c.id = o.category_id
LEFT JOIN LATERAL (SELECT round(avg(r.rating), 1) AS rating, count(*) AS n FROM booking_request b
  JOIN review r ON r.booking_id = b.id AND r.consumer_subject = b.consumer_subject AND r.published
  WHERE b.offer_id = o.id AND b.status = 'completed') rt ON true
WHERE o.active AND o.city = 'almaty'
  AND (CAST(NULL AS uuid) IS NULL OR o.category_id = NULL)
  AND (o.category_id IS NULL OR (c.active AND (c.cities IS NULL OR 'almaty' = ANY(c.cities))))
  AND ('' = '' OR strpos(lower(concat_ws(' ', o.title, o.title_kk, o.title_en, o.summary, o.summary_kk, o.summary_en)), lower('')) > 0)
  AND (CAST(NULL AS integer) IS NULL OR offer_price(o.id, o.price_type, o.price_from) >= NULL)
  AND (CAST(NULL AS integer) IS NULL OR offer_price(o.id, o.price_type, o.price_from) <= NULL)
  AND (CAST(NULL AS numeric) IS NULL OR rt.rating >= NULL);
SELECT o.id, o.title, o.summary, o.category_id, offer_price(o.id, o.price_type, o.price_from) AS price_from, o.price_type, o.currency,
  coalesce((SELECT g.image_key FROM service_offer_image g WHERE g.offer_id = o.id AND g.available ORDER BY g.sort_order, g.id LIMIT 1), o.image_key) AS image_key,
  rt.rating, coalesce(rt.n, 0) AS reviews,
  EXISTS (SELECT 1 FROM user_favorite f WHERE f.subject = 'hs-consumer-' || :c AND f.offer_id = o.id) AS favorite
FROM (SELECT o.id AS offer_id, o.created_at AS listed_at, o.featured AS pinned,
        (SELECT count(*) FROM booking_request b WHERE b.offer_id = o.id AND b.status NOT IN ('declined', 'cancelled')) AS demand
      FROM service_offer o
      LEFT JOIN service_category c ON c.id = o.category_id
      WHERE o.active AND o.city = 'almaty'
        AND (CAST(NULL AS uuid) IS NULL OR o.category_id = NULL)
        AND (o.category_id IS NULL OR (c.active AND (c.cities IS NULL OR 'almaty' = ANY(c.cities))))
        AND ('' = '' OR strpos(lower(concat_ws(' ', o.title, o.title_kk, o.title_en, o.summary, o.summary_kk, o.summary_en)), lower('')) > 0)
        AND (CAST(NULL AS integer) IS NULL OR offer_price(o.id, o.price_type, o.price_from) >= NULL)
        AND (CAST(NULL AS integer) IS NULL OR offer_price(o.id, o.price_type, o.price_from) <= NULL)
      ORDER BY pinned DESC, demand DESC, listed_at, offer_id LIMIT 21 OFFSET 0) ranked
JOIN service_offer o ON o.id = ranked.offer_id
LEFT JOIN LATERAL (SELECT round(avg(r.rating), 1) AS rating, count(*) AS n FROM booking_request b
  JOIN review r ON r.booking_id = b.id AND r.consumer_subject = b.consumer_subject AND r.published
  WHERE b.offer_id = o.id AND b.status = 'completed') rt ON true
ORDER BY pinned DESC, demand DESC, listed_at, offer_id;
END;
