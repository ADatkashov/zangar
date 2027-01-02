package com.zangar.homeservices.geo.infrastructure;

import com.zangar.homeservices.shared.Defaults;
import com.zangar.homeservices.geo.application.control.CityAdminModels.CityAdminView;
import com.zangar.homeservices.geo.application.control.CityAdminModels.CityCreate;
import com.zangar.homeservices.geo.application.control.CityAdminModels.CityInput;
import com.zangar.homeservices.web.ControlAudit;
import java.util.List;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Repository;

/** The city table as Control edits it. */
@Repository
public class CityAdminRepository {
    private final JdbcClient jdbc;

    CityAdminRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public List<CityAdminView> all() {
        return jdbc.sql("""
                        SELECT slug, name_ru, name_kk, name_en, active, center_lat, center_lon,
                               south, west, north, east
                        FROM city ORDER BY (slug = '""" + Defaults.CITY + "') DESC, slug")
                .query((rs, n) -> new CityAdminView(rs.getString("slug"), rs.getString("name_ru"), rs.getString("name_kk"),
                        rs.getString("name_en"), rs.getBoolean("active"),
                        rs.getObject("center_lat", Double.class), rs.getObject("center_lon", Double.class),
                        rs.getObject("south", Double.class), rs.getObject("west", Double.class),
                        rs.getObject("north", Double.class), rs.getObject("east", Double.class))).list();
    }

    /** @return 0 when the slug is taken */
    public int insert(CityCreate in) {
        return jdbc.sql("""
                        INSERT INTO city (slug, name_ru, name_kk, name_en, active, center_lat, center_lon,
                                          south, west, north, east)
                        VALUES (:slug, :ru, :kk, :en, :a, :clat, :clon, :s, :w, :n, :e)
                        ON CONFLICT (slug) DO NOTHING
                        """)
                .param("slug", in.slug())
                .param("ru", in.nameRu().strip()).param("kk", in.nameKk().strip()).param("en", in.nameEn().strip())
                .param("a", Boolean.TRUE.equals(in.active()))
                .param("clat", in.centerLat()).param("clon", in.centerLon())
                .param("s", in.south()).param("w", in.west()).param("n", in.north()).param("e", in.east())
                .update();
    }

    public int update(String slug, CityInput in) {
        int updated = jdbc.sql("""
                        UPDATE city SET name_ru = :ru, name_kk = :kk, name_en = :en, active = :a,
                                        center_lat = :clat, center_lon = :clon,
                                        south = :s, west = :w, north = :n, east = :e
                        WHERE slug = :slug
                        """)
                .param("slug", slug)
                .param("ru", in.nameRu().strip()).param("kk", in.nameKk().strip()).param("en", in.nameEn().strip())
                .param("a", in.active() == null || in.active())
                .param("clat", in.centerLat()).param("clon", in.centerLon())
                .param("s", in.south()).param("w", in.west()).param("n", in.north()).param("e", in.east())
                .update();
        return updated;
    }

    public CityAdminView one(String slug) {
        return jdbc.sql("""
                        SELECT slug, name_ru, name_kk, name_en, active, center_lat, center_lon,
                               south, west, north, east
                        FROM city WHERE slug = :slug""")
                .param("slug", slug)
                .query((rs, n) -> new CityAdminView(rs.getString("slug"), rs.getString("name_ru"), rs.getString("name_kk"),
                        rs.getString("name_en"), rs.getBoolean("active"),
                        rs.getObject("center_lat", Double.class), rs.getObject("center_lon", Double.class),
                        rs.getObject("south", Double.class), rs.getObject("west", Double.class),
                        rs.getObject("north", Double.class), rs.getObject("east", Double.class))).single();
    }

    public void audit(Jwt actor, String action, Object resource) {
        ControlAudit.record(jdbc, actor, action, resource);
    }
}
