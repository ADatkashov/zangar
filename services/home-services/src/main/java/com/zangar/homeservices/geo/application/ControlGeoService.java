package com.zangar.homeservices.geo.application;

import com.zangar.homeservices.geo.application.ControlGeoDtos.*;
import com.zangar.homeservices.geo.domain.ZoneGeometry;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlAudit;
import com.zangar.homeservices.web.ControlQuery;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Districts and service zones. A zone is a validated polygon of one city with the districts and categories it serves. */
@Service
public class ControlGeoService {
    private static final Pattern NUMBER = Pattern.compile("-?\\d+(?:\\.\\d+)?(?:[eE][+-]?\\d+)?");
    private static final String ZONE_SELECT = "SELECT z.id, z.city_slug, z.name, z.color, z.active, z.all_categories, z.area_km2, "
            + "CAST(z.polygon AS text), z.updated_at FROM geo_zone z";

    private final JdbcClient jdbc;

    public ControlGeoService(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    private static ApiException unprocessable(String code, String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, code, message);
    }

    private void requireCity(String city) {
        if (jdbc.sql("SELECT count(*) FROM city WHERE slug = :c").param("c", city).query(Long.class).single() == 0) {
            throw unprocessable("invalid_city", "Unknown city");
        }
    }

    // ---- districts ----------------------------------------------------------------------------------------------

    @Transactional(readOnly = true)
    public List<District> districts(String city) {
        return jdbc.sql("SELECT id, city_slug, name_ru, name_kk, name_en, active FROM geo_district WHERE (CAST(:c AS text) IS NULL OR city_slug = :c) "
                        + "ORDER BY city_slug, lower(name_ru), id LIMIT 500").param("c", ControlQuery.blankToNull(city))
                .query((rs, n) -> new District(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4),
                        rs.getString(5), rs.getBoolean(6))).list();
    }

    @Transactional
    public District createDistrict(Jwt actor, DistrictInput in) {
        requireCity(in.city());
        UUID id = UUID.randomUUID();
        try {
            jdbc.sql("INSERT INTO geo_district(id, city_slug, name_ru, name_kk, name_en, active) VALUES (:id, :c, :ru, :kk, :en, :a)")
                    .param("id", id).param("c", in.city()).param("ru", in.nameRu().strip()).param("kk", in.nameKk().strip())
                    .param("en", in.nameEn().strip()).param("a", in.active() == null || in.active()).update();
        } catch (DuplicateKeyException dup) {
            throw new ApiException(HttpStatus.CONFLICT, "district_exists", "A district with this name exists in the city");
        }
        ControlAudit.record(jdbc, actor, "geo_district.create", id);
        return district(id);
    }

    @Transactional
    public District updateDistrict(Jwt actor, UUID id, DistrictInput in) {
        int n;
        try {
            n = jdbc.sql("UPDATE geo_district SET name_ru = :ru, name_kk = :kk, name_en = :en, active = coalesce(:a, active) WHERE id = :id AND city_slug = :c")
                    .param("id", id).param("c", in.city()).param("ru", in.nameRu().strip()).param("kk", in.nameKk().strip())
                    .param("en", in.nameEn().strip()).param("a", in.active()).update();
        } catch (DuplicateKeyException dup) {
            throw new ApiException(HttpStatus.CONFLICT, "district_exists", "A district with this name exists in the city");
        }
        if (n == 0) {
            throw new ApiException(HttpStatus.NOT_FOUND, "district_not_found", "District not found in this city");
        }
        ControlAudit.record(jdbc, actor, "geo_district.update", id);
        return district(id);
    }

    private District district(UUID id) {
        return jdbc.sql("SELECT id, city_slug, name_ru, name_kk, name_en, active FROM geo_district WHERE id = :id").param("id", id)
                .query((rs, n) -> new District(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4),
                        rs.getString(5), rs.getBoolean(6))).single();
    }

    // ---- zones --------------------------------------------------------------------------------------------------

    private static List<double[]> parse(String json) {
        List<double[]> out = new ArrayList<>();
        Matcher m = NUMBER.matcher(json);
        while (m.find()) {
            double lat = Double.parseDouble(m.group());
            if (!m.find()) {
                break;
            }
            out.add(new double[]{lat, Double.parseDouble(m.group())});
        }
        return out;
    }

    private Zone zone(java.sql.ResultSet rs, int n) throws java.sql.SQLException {
        UUID id = rs.getObject(1, UUID.class);
        List<Vertex> poly = parse(rs.getString(8)).stream().map(v -> new Vertex(v[0], v[1])).toList();
        List<UUID> cats = jdbc.sql("SELECT category_id FROM geo_zone_category WHERE zone_id = :z ORDER BY category_id").param("z", id)
                .query(UUID.class).list();
        List<ZoneDistrict> districts = jdbc.sql("SELECT d.id, d.name_ru, l.partial FROM geo_zone_district l JOIN geo_district d ON d.id = l.district_id "
                        + "WHERE l.zone_id = :z ORDER BY lower(d.name_ru), d.id").param("z", id)
                .query((r, i) -> new ZoneDistrict(r.getObject(1, UUID.class), r.getString(2), r.getBoolean(3))).list();
        return new Zone(id, rs.getString(2), rs.getString(3), rs.getString(4), rs.getBoolean(5), rs.getBoolean(6), rs.getBigDecimal(7),
                poly, cats, districts, rs.getObject(9, OffsetDateTime.class));
    }

    @Transactional(readOnly = true)
    public ZonePage zones(String city, String status, String q, int limit, int offset) {
        ControlQuery.page(limit, offset, 100);
        if (status != null && !status.isEmpty() && !status.equals("active") && !status.equals("inactive")) {
            throw ControlQuery.invalid("Unknown status");
        }
        String st = status == null || status.isEmpty() ? null : status;
        String where = " WHERE (CAST(:c AS text) IS NULL OR z.city_slug = :c) AND (CAST(:st AS text) IS NULL OR (z.active = (:st = 'active')))"
                + " AND (:q = '' OR strpos(lower(z.name), lower(:q)) > 0)";
        String c = ControlQuery.blankToNull(city);
        String text = ControlQuery.text(q);
        List<Zone> items = jdbc.sql(ZONE_SELECT + where + " ORDER BY lower(z.name), z.id LIMIT :limit OFFSET :offset")
                .param("c", c).param("st", st).param("q", text).param("limit", limit).param("offset", offset).query(this::zone).list();
        long[] counts = jdbc.sql("SELECT count(*), count(*) FILTER (WHERE z.active), count(*) FILTER (WHERE NOT z.active) FROM geo_zone z"
                        + " WHERE (CAST(:c AS text) IS NULL OR z.city_slug = :c) AND (:q = '' OR strpos(lower(z.name), lower(:q)) > 0)")
                .param("c", c).param("q", text).query((rs, n) -> new long[]{rs.getLong(1), rs.getLong(2), rs.getLong(3)}).single();
        long total = st == null ? counts[0] : "active".equals(st) ? counts[1] : counts[2];
        return new ZonePage(total, counts[1], counts[2], items);
    }

    @Transactional(readOnly = true)
    public Zone getZone(UUID id) {
        return jdbc.sql(ZONE_SELECT + " WHERE z.id = :id").param("id", id).query(this::zone).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "zone_not_found", "Zone not found"));
    }

    @Transactional
    public Zone createZone(Jwt actor, ZoneInput in) {
        UUID id = UUID.randomUUID();
        BigDecimal area = validate(in);
        try {
            jdbc.sql("INSERT INTO geo_zone(id, city_slug, name, color, active, all_categories, polygon, area_km2) "
                            + "VALUES (:id, :c, :n, :col, :a, :all, CAST(:p AS jsonb), :area)")
                    .param("id", id).param("c", in.city()).param("n", in.name().strip())
                    .param("col", in.color() == null ? "#8B5CF6" : in.color().toUpperCase()).param("a", in.active() == null || in.active())
                    .param("all", in.allCategories() == null || in.allCategories()).param("p", polygonJson(in)).param("area", area).update();
        } catch (DuplicateKeyException dup) {
            throw new ApiException(HttpStatus.CONFLICT, "zone_exists", "A zone with this name exists in the city");
        }
        links(id, in);
        ControlAudit.record(jdbc, actor, "geo_zone.create", id);
        return getZone(id);
    }

    @Transactional
    public Zone updateZone(Jwt actor, UUID id, ZoneInput in) {
        String city = jdbc.sql("SELECT city_slug FROM geo_zone WHERE id = :id FOR UPDATE").param("id", id).query(String.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "zone_not_found", "Zone not found"));
        if (!city.equals(in.city())) {
            throw unprocessable("city_immutable", "A zone cannot move to another city");
        }
        BigDecimal area = validate(in);
        try {
            jdbc.sql("UPDATE geo_zone SET name = :n, color = coalesce(:col, color), active = coalesce(:a, active), "
                            + "all_categories = :all, polygon = CAST(:p AS jsonb), area_km2 = :area, "
                            + "updated_at = current_timestamp WHERE id = :id")
                    .param("id", id).param("n", in.name().strip()).param("col", in.color() == null ? null : in.color().toUpperCase())
                    .param("a", in.active()).param("all", in.allCategories() == null || in.allCategories()).param("p", polygonJson(in)).param("area", area).update();
        } catch (DuplicateKeyException dup) {
            throw new ApiException(HttpStatus.CONFLICT, "zone_exists", "A zone with this name exists in the city");
        }
        jdbc.sql("DELETE FROM geo_zone_district WHERE zone_id = :z").param("z", id).update();
        jdbc.sql("DELETE FROM geo_zone_category WHERE zone_id = :z").param("z", id).update();
        links(id, in);
        ControlAudit.record(jdbc, actor, "geo_zone.update", id);
        return getZone(id);
    }

    private BigDecimal validate(ZoneInput in) {
        requireCity(in.city());
        List<double[]> poly = in.polygon().stream().map(v -> new double[]{v.lat(), v.lon()}).toList();
        String problem = ZoneGeometry.problem(poly);
        if (problem != null) {
            throw unprocessable("invalid_polygon", problem);
        }
        boolean all = in.allCategories() == null || in.allCategories();
        if (!all && (in.categoryIds() == null || in.categoryIds().isEmpty())) {
            throw unprocessable("categories_required", "Choose at least one category or serve all categories");
        }
        checkMembers(in);
        return BigDecimal.valueOf(ZoneGeometry.areaKm2(poly)).setScale(2, RoundingMode.HALF_UP).max(new BigDecimal("0.01"));
    }

    private void checkMembers(ZoneInput in) {
        Set<UUID> seen = new HashSet<>();
        for (var d : in.districts() == null ? List.<ZoneDistrictLink>of() : in.districts()) {
            if (!seen.add(d.districtId())) {
                throw unprocessable("duplicate_district", "A district appears once");
            }
            if (jdbc.sql("SELECT count(*) FROM geo_district WHERE id = :d AND city_slug = :c").param("d", d.districtId()).param("c", in.city())
                    .query(Long.class).single() == 0) {
                throw unprocessable("invalid_district", "Unknown district for this city");
            }
        }
        Set<UUID> cats = new HashSet<>();
        for (UUID c : in.categoryIds() == null ? List.<UUID>of() : in.categoryIds()) {
            if (!cats.add(c) || jdbc.sql("SELECT count(*) FROM service_category WHERE id = :c").param("c", c).query(Long.class).single() == 0) {
                throw unprocessable("invalid_category", "Unknown or repeated category");
            }
        }
    }

    private void links(UUID zone, ZoneInput in) {
        for (var d : in.districts() == null ? List.<ZoneDistrictLink>of() : in.districts()) {
            jdbc.sql("INSERT INTO geo_zone_district(zone_id, district_id, partial) VALUES (:z, :d, :p)")
                    .param("z", zone).param("d", d.districtId()).param("p", Boolean.TRUE.equals(d.partial())).update();
        }
        if (Boolean.FALSE.equals(in.allCategories())) {
            for (UUID c : in.categoryIds()) {
                jdbc.sql("INSERT INTO geo_zone_category(zone_id, category_id) VALUES (:z, :c)").param("z", zone).param("c", c).update();
            }
        }
    }

    private static String polygonJson(ZoneInput in) {
        StringBuilder sb = new StringBuilder("[");
        for (int i = 0; i < in.polygon().size(); i++) {
            var v = in.polygon().get(i);
            sb.append(i == 0 ? "" : ",").append('[').append(v.lat()).append(',').append(v.lon()).append(']');
        }
        return sb.append(']').toString();
    }
}
