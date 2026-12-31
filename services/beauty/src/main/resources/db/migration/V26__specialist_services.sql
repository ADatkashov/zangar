-- Which specialists perform which service (matrix B2). A service without rows stays open to every specialist of the
-- salon, so existing salons behave as before. Adds one table; no existing row changes.
SET LOCAL lock_timeout = '10s';

CREATE TABLE specialist_service (
    service_id    uuid NOT NULL,
    specialist_id uuid NOT NULL,
    partner_id    uuid NOT NULL REFERENCES partner (id),
    city_id       uuid NOT NULL,
    PRIMARY KEY (service_id, specialist_id),
    FOREIGN KEY (service_id, partner_id) REFERENCES service_offer (id, partner_id) ON DELETE CASCADE,
    FOREIGN KEY (specialist_id, partner_id) REFERENCES specialist (id, partner_id) ON DELETE CASCADE
);
CREATE INDEX idx_specialist_service_partner ON specialist_service (partner_id);

CREATE TRIGGER city_key_fill BEFORE INSERT OR UPDATE OF partner_id ON specialist_service
    FOR EACH ROW EXECUTE FUNCTION city_key_fill('partner_id', 'partner', 'p.city_id');

-- Register for the city report and the city move by wrapping, without restating the earlier lists.
ALTER FUNCTION city_key_sources() RENAME TO city_key_sources_before_v26;
CREATE FUNCTION city_key_sources()
RETURNS TABLE (ord integer, child text, ref_column text, parent text, city_expr text)
LANGUAGE sql STABLE SET search_path = public, pg_temp AS $$
    SELECT * FROM city_key_sources_before_v26()
    UNION ALL
    VALUES (2601, 'specialist_service', 'partner_id', 'partner', 'p.city_id')
$$;

ALTER FUNCTION city_move_catalog() RENAME TO city_move_catalog_before_v26;
CREATE FUNCTION city_move_catalog()
RETURNS TABLE (table_name text, placement text, via_column text, via_table text, key_columns text)
LANGUAGE sql IMMUTABLE AS $$
    SELECT * FROM city_move_catalog_before_v26()
    UNION ALL
    VALUES ('specialist_service', 'city', NULL::text, NULL::text, NULL::text)
$$;

CREATE TRIGGER zz_city_move_guard BEFORE INSERT OR UPDATE OR DELETE ON specialist_service
    FOR EACH ROW EXECUTE FUNCTION city_move_guard();
