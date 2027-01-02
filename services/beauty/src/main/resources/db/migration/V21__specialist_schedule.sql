-- A specialist's own weekly hours and breaks. Without schedule rows the specialist follows the salon's hours; dated
-- blocks stay in specialist_time_off. city_id follows V15: filled from the salon, never defaulted.
SET LOCAL lock_timeout = '10s';

CREATE TABLE specialist_schedule (
    specialist_id uuid     NOT NULL,
    partner_id    uuid     NOT NULL REFERENCES partner (id),
    weekday       smallint NOT NULL CHECK (weekday BETWEEN 1 AND 7),
    start_time    time     NOT NULL,
    end_time      time     NOT NULL CHECK (end_time > start_time),
    city_id       uuid     NOT NULL,
    PRIMARY KEY (specialist_id, weekday),
    FOREIGN KEY (specialist_id, partner_id) REFERENCES specialist (id, partner_id)
);
CREATE INDEX idx_specialist_schedule_partner ON specialist_schedule (partner_id);

CREATE TABLE specialist_break (
    specialist_id uuid     NOT NULL,
    partner_id    uuid     NOT NULL REFERENCES partner (id),
    weekday       smallint NOT NULL CHECK (weekday BETWEEN 1 AND 7),
    start_time    time     NOT NULL,
    end_time      time     NOT NULL CHECK (end_time > start_time),
    city_id       uuid     NOT NULL,
    PRIMARY KEY (specialist_id, weekday, start_time),
    FOREIGN KEY (specialist_id, partner_id) REFERENCES specialist (id, partner_id)
);
CREATE INDEX idx_specialist_break_partner ON specialist_break (partner_id);

CREATE TRIGGER city_key_fill BEFORE INSERT OR UPDATE OF partner_id ON specialist_schedule
    FOR EACH ROW EXECUTE FUNCTION city_key_fill('partner_id', 'partner', 'p.city_id');
CREATE TRIGGER city_key_fill BEFORE INSERT OR UPDATE OF partner_id ON specialist_break
    FOR EACH ROW EXECUTE FUNCTION city_key_fill('partner_id', 'partner', 'p.city_id');

-- Register both in the city report and backfill without restating the earlier list.
ALTER FUNCTION city_key_sources() RENAME TO city_key_sources_before_v21;
CREATE FUNCTION city_key_sources()
RETURNS TABLE (ord integer, child text, ref_column text, parent text, city_expr text)
LANGUAGE sql STABLE SET search_path = public, pg_temp AS $$
    SELECT * FROM city_key_sources_before_v21()
    UNION ALL
    VALUES (2101, 'specialist_schedule', 'partner_id', 'partner', 'p.city_id'),
           (2102, 'specialist_break', 'partner_id', 'partner', 'p.city_id')
$$;
