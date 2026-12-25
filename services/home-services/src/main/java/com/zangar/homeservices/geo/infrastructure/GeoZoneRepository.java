package com.zangar.homeservices.geo.infrastructure;

import com.zangar.homeservices.geo.application.control.ControlGeoDtos.Vertex;
import com.zangar.homeservices.geo.application.control.ControlGeoDtos.Zone;
import com.zangar.homeservices.geo.application.control.ControlGeoDtos.ZoneDistrict;
import com.zangar.homeservices.geo.application.control.ControlGeoDtos.ZoneDistrictLink;
import com.zangar.homeservices.geo.application.control.ControlGeoDtos.ZoneInput;
import com.zangar.homeservices.web.ControlAudit;
import java.math.BigDecimal;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Repository;

/** Service zones with their polygon, categories and districts. */
@Repository
public class GeoZoneRepository {
    private static final Pattern NUMBER = Pattern.compile("-?\\d+(?:\\.\\d+)?(?:[eE][+-]?\\d+)?");
    private static final String ZONE_SELECT = "SELECT z.id, z.city_slug, z.name, z.color, z.active, z.all_categories, z.area_km2, "
            + "CAST(z.polygon AS text), z.updated_at FROM geo_zone z";

    private final JdbcClient jdbc;

    GeoZoneRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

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

    /** The filtered page of zones. */
    public List<Zone> list(String c, String st, String text, int limit, int offset) {
        String where = " WHERE (CAST(:c AS text) IS NULL OR z.city_slug = :c) AND (CAST(:st AS text) IS NULL OR (z.active = (:st = 'active')))"
                + " AND (:q = '' OR strpos(lower(z.name), lower(:q)) > 0)";
        return jdbc.sql(ZONE_SELECT + where + " ORDER BY lower(z.name), z.id LIMIT :limit OFFSET :offset")
                .param("c", c).param("st", st).param("q", text).param("limit", limit).param("offset", offset).query(this::zone).list();
    }

    /** Total, active and inactive zones under the city and text filters. */
    public long[] counts(String c, String text) {
        return jdbc.sql("SELECT count(*), count(*) FILTER (WHERE z.active), count(*) FILTER (WHERE NOT z.active) FROM geo_zone z"
                        + " WHERE (CAST(:c AS text) IS NULL OR z.city_slug = :c) AND (:q = '' OR strpos(lower(z.name), lower(:q)) > 0)")
                .param("c", c).param("q", text).query((rs, n) -> new long[]{rs.getLong(1), rs.getLong(2), rs.getLong(3)}).single();
    }

    public Optional<Zone> find(UUID id) {
        return jdbc.sql(ZONE_SELECT + " WHERE z.id = :id").param("id", id).query(this::zone).optional();
    }

    /** The zone's city, with the row locked for update. */
    public Optional<String> lockCity(UUID id) {
        return jdbc.sql("SELECT city_slug FROM geo_zone WHERE id = :id FOR UPDATE").param("id", id).query(String.class).optional();
    }

    public void insert(UUID id, ZoneInput in, BigDecimal area) {
        jdbc.sql("INSERT INTO geo_zone(id, city_slug, name, color, active, all_categories, polygon, area_km2) "
                        + "VALUES (:id, :c, :n, :col, :a, :all, CAST(:p AS jsonb), :area)")
                .param("id", id).param("c", in.city()).param("n", in.name().strip())
                .param("col", in.color() == null ? "#8B5CF6" : in.color().toUpperCase()).param("a", in.active() == null || in.active())
                .param("all", in.allCategories() == null || in.allCategories()).param("p", polygonJson(in)).param("area", area).update();
    }

    public void update(UUID id, ZoneInput in, BigDecimal area) {
        jdbc.sql("UPDATE geo_zone SET name = :n, color = coalesce(:col, color), active = coalesce(:a, active), "
                        + "all_categories = :all, polygon = CAST(:p AS jsonb), area_km2 = :area, "
                        + "updated_at = current_timestamp WHERE id = :id")
                .param("id", id).param("n", in.name().strip()).param("col", in.color() == null ? null : in.color().toUpperCase())
                .param("a", in.active()).param("all", in.allCategories() == null || in.allCategories()).param("p", polygonJson(in)).param("area", area).update();
    }

    public void unlink(UUID id) {
        jdbc.sql("DELETE FROM geo_zone_district WHERE zone_id = :z").param("z", id).update();
        jdbc.sql("DELETE FROM geo_zone_category WHERE zone_id = :z").param("z", id).update();
    }

    public boolean districtInCity(UUID districtId, String city) {
        return jdbc.sql("SELECT count(*) FROM geo_district WHERE id = :d AND city_slug = :c").param("d", districtId).param("c", city)
                .query(Long.class).single() != 0;
    }

    public boolean categoryExists(UUID c) {
        return jdbc.sql("SELECT count(*) FROM service_category WHERE id = :c").param("c", c).query(Long.class).single() != 0;
    }

    public void link(UUID zone, ZoneInput in) {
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
    public void audit(Jwt actor, String action, Object resource) {
        ControlAudit.record(jdbc, actor, action, resource);
    }
}
