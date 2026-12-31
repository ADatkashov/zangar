package com.zangar.platformcore.cities.infrastructure;

import com.zangar.platformcore.cities.domain.City;
import com.zangar.platformcore.cities.domain.CityRecord;
import com.zangar.platformcore.cities.domain.Region;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

@Repository
@ConditionalOnProperty(name = "zangar.core.cities.enabled", havingValue = "true")
public class CityRepository {
    private final JdbcTemplate jdbc;

    CityRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /** Serialises writers of the module until the transaction ends, so checks and publications cannot interleave. */
    public void lock() {
        jdbc.queryForList("SELECT pg_advisory_xact_lock(hashtext('platform-core.cities'))");
    }

    public List<CityRecord> findAll() {
        return jdbc.query("SELECT * FROM geo_city ORDER BY slug", (rs, i) -> map(rs));
    }

    public Optional<CityRecord> find(UUID id) {
        return jdbc.query("SELECT * FROM geo_city WHERE id = ?", (rs, i) -> map(rs), id).stream().findFirst();
    }

    public List<CityRecord> inRegion(UUID regionId) {
        return jdbc.query("SELECT * FROM geo_city WHERE region_id = ? AND NOT withdrawn ORDER BY slug",
                (rs, i) -> map(rs), regionId);
    }

    public void save(CityRecord record) {
        City city = record.city();
        City.Details d = city.details();
        City.Point c = d.center() == null ? new City.Point(null, null) : d.center();
        City.Bounds b = d.bounds() == null ? new City.Bounds(null, null, null, null) : d.bounds();
        jdbc.update("""
                INSERT INTO geo_city (id, slug, region_id, name_ru, name_kk, name_en, time_zone, center_lat,
                    center_lon, south, west, north, east, active, withdrawn, managed_by, version)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT (id) DO UPDATE SET region_id = excluded.region_id, name_ru = excluded.name_ru,
                    name_kk = excluded.name_kk, name_en = excluded.name_en, time_zone = excluded.time_zone,
                    center_lat = excluded.center_lat, center_lon = excluded.center_lon, south = excluded.south,
                    west = excluded.west, north = excluded.north, east = excluded.east, active = excluded.active,
                    withdrawn = excluded.withdrawn, managed_by = excluded.managed_by, version = excluded.version,
                    updated_at = current_timestamp""",
                city.id(), city.slug(), d.regionId(), d.nameRu(), d.nameKk(), d.nameEn(), d.timeZone(), c.lat(),
                c.lon(), b.south(), b.west(), b.north(), b.east(), d.active(), record.withdrawn(),
                record.managedBy(), record.version());
    }

    public List<Region> regions() {
        return jdbc.query("SELECT * FROM geo_region ORDER BY country_code, code", (rs, i) -> region(rs));
    }

    public Optional<Region> region(UUID id) {
        return jdbc.query("SELECT * FROM geo_region WHERE id = ?", (rs, i) -> region(rs), id).stream().findFirst();
    }

    public boolean regionExists(String countryCode, String code) {
        return Boolean.TRUE.equals(jdbc.queryForObject("SELECT EXISTS (SELECT 1 FROM geo_region WHERE "
                + "country_code = ? AND code = ?)", Boolean.class, countryCode, code));
    }

    public void save(Region region) {
        jdbc.update("""
                INSERT INTO geo_region (id, country_code, code, name_ru, name_kk, name_en, version)
                VALUES (?, ?, ?, ?, ?, ?, ?) ON CONFLICT (id) DO UPDATE SET name_ru = excluded.name_ru,
                    name_kk = excluded.name_kk, name_en = excluded.name_en, version = excluded.version""",
                region.id(), region.countryCode(), region.code(), region.nameRu(), region.nameKk(), region.nameEn(),
                region.version());
    }

    public void audit(String actor, String action, UUID target, int version) {
        jdbc.update("INSERT INTO city_audit (actor, action, target_id, version) VALUES (?, ?, ?, ?)", actor, action,
                target, version);
    }

    public List<Map<String, Object>> auditOf(UUID target) {
        return jdbc.queryForList("SELECT actor, action, version, created_at::text AS at FROM city_audit "
                + "WHERE target_id = ? ORDER BY id", target);
    }

    private static CityRecord map(ResultSet rs) throws SQLException {
        City.Point center = rs.getBigDecimal("center_lat") == null ? null
                : new City.Point(rs.getBigDecimal("center_lat"), rs.getBigDecimal("center_lon"));
        City.Bounds bounds = rs.getBigDecimal("south") == null ? null
                : new City.Bounds(rs.getBigDecimal("south"), rs.getBigDecimal("west"), rs.getBigDecimal("north"),
                        rs.getBigDecimal("east"));
        City.Details details = new City.Details(rs.getObject("region_id", UUID.class), rs.getString("name_ru"),
                rs.getString("name_kk"), rs.getString("name_en"), rs.getString("time_zone"), center, bounds,
                rs.getBoolean("active"));
        return new CityRecord(new City(rs.getObject("id", UUID.class), rs.getString("slug"), details),
                rs.getString("managed_by"), rs.getBoolean("withdrawn"), rs.getInt("version"));
    }

    private static Region region(ResultSet rs) throws SQLException {
        return new Region(rs.getObject("id", UUID.class), rs.getString("country_code"), rs.getString("code"),
                rs.getString("name_ru"), rs.getString("name_kk"), rs.getString("name_en"), rs.getInt("version"));
    }
}
