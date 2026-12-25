package com.zangar.homeservices.geo.api.control;

import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlAudit;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Control geography directory and transactional updates (097–098). */
@RestController
@RequestMapping("/api/v1")
class AdminGeoController {

    record CityAdminView(String slug, String nameRu, String nameKk, String nameEn, boolean active,
                         Double centerLat, Double centerLon, Double south, Double west, Double north, Double east) {}

    record CityInput(@NotBlank @Size(max = 120) String nameRu,
                     @NotBlank @Size(max = 120) String nameKk,
                     @NotBlank @Size(max = 120) String nameEn,
                     Boolean active, Double centerLat, Double centerLon,
                     Double south, Double west, Double north, Double east) {
        private static boolean outside(Double value, double bound) {
            return value != null && (!Double.isFinite(value) || Math.abs(value) > bound);
        }

        void validateBox() {
            if (outside(centerLat, 90) || outside(south, 90) || outside(north, 90)
                    || outside(centerLon, 180) || outside(west, 180) || outside(east, 180)) {
                throw invalidBox("Latitude or longitude outside geographic bounds");
            }
            boolean anyBox = south != null || west != null || north != null || east != null;
            boolean allBox = south != null && west != null && north != null && east != null;
            if (anyBox && !allBox) {
                throw invalidBox("A city geo box needs all four bounds or none");
            }
            if (allBox && (south >= north || west >= east)) {
                throw invalidBox("Geo box south/west must be below north/east");
            }
            if ((centerLat == null) != (centerLon == null)) {
                throw invalidBox("Center coordinates come as a pair");
            }
            if (allBox && centerLat != null
                    && (centerLat < south || centerLat > north || centerLon < west || centerLon > east)) {
                throw invalidBox("City center must lie inside its geo box");
            }
        }

        private static ApiException invalidBox(String message) {
            return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_geo_box", message);
        }
    }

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

    @PutMapping("/control/cities/{slug}")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    CityAdminView update(@AuthenticationPrincipal Jwt actor, @PathVariable String slug, @Valid @RequestBody CityInput in) {
        in.validateBox();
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
        if (updated == 0) {
            throw new ApiException(HttpStatus.NOT_FOUND, "city_not_found", "City not found");
        }
        ControlAudit.record(jdbc, actor, "city.update", slug);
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
}
