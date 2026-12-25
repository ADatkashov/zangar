package com.zangar.homeservices.geo.infrastructure;

import com.zangar.homeservices.shared.Defaults;
import com.zangar.homeservices.geo.application.GeoViews.CityListView;
import com.zangar.homeservices.geo.application.GeoViews.CityView;
import java.util.List;
import java.util.Optional;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Active cities as the order flow sees them. */
@Repository
public class CityRepository {
    private final JdbcClient jdbc;

    CityRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Optional<CityView> find(String slug) {
        return jdbc.sql("SELECT slug, center_lat, center_lon, south, west, north, east FROM city WHERE slug = :s AND active AND south IS NOT NULL")
                .param("s", slug)
                .query((rs, n) -> new CityView(rs.getString("slug"), rs.getDouble("center_lat"), rs.getDouble("center_lon"),
                        rs.getDouble("south"), rs.getDouble("west"), rs.getDouble("north"), rs.getDouble("east")))
                .optional();
    }

    /** @param l a validated language code */
    public List<CityListView> list(String l) {
        return jdbc.sql("SELECT slug, name_" + l + " FROM city WHERE active AND south IS NOT NULL ORDER BY (slug = '" + Defaults.CITY + "') DESC, slug")
                .query((rs, n) -> new CityListView(rs.getString("slug"), rs.getString("name_" + l)))
                .list();
    }
}
