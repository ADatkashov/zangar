package com.zangar.homeservices.geo;

import java.util.List;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * Control's read-only geography dictionary (slot 097): every city row with its
 * trilingual names, visibility and geo box. Editing city settings (098) and
 * coverage zones (099) have no contract and are not exposed here.
 */
@RestController
@RequestMapping("/api/v1")
class AdminGeoController {

    record CityAdminView(String slug, String nameRu, String nameKk, String nameEn, boolean active,
                         Double centerLat, Double centerLon, Double south, Double west, Double north, Double east) {}

    private final JdbcClient jdbc;

    AdminGeoController(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    @GetMapping("/control/cities")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<CityAdminView> cities() {
        return jdbc.sql("""
                        SELECT slug, name_ru, name_kk, name_en, active, center_lat, center_lon,
                               south, west, north, east
                        FROM city ORDER BY (slug = 'almaty') DESC, slug""")
                .query((rs, n) -> new CityAdminView(rs.getString("slug"), rs.getString("name_ru"), rs.getString("name_kk"),
                        rs.getString("name_en"), rs.getBoolean("active"),
                        rs.getObject("center_lat", Double.class), rs.getObject("center_lon", Double.class),
                        rs.getObject("south", Double.class), rs.getObject("west", Double.class),
                        rs.getObject("north", Double.class), rs.getObject("east", Double.class))).list();
    }
}
