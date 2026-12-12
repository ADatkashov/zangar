package com.zangar.homeservices.geo;

import com.zangar.homeservices.geo.GeoProvider.Area;
import com.zangar.homeservices.geo.GeoProvider.Place;
import com.zangar.homeservices.geo.RouteProvider.Route;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

/** Address search, reverse lookup and routing for the order flow, limited to the box of the customer's city. */
@RestController
@RequestMapping("/api/v1/me/geo")
class GeoController {
    record PlaceView(String label, String street, double latitude, double longitude) {}

    record CityView(String city, double centerLatitude, double centerLongitude, double south, double west, double north, double east) {}

    record CityListView(String slug, String name) {}

    record RouteView(double distanceMeters, double durationSeconds, String profile) {}

    private static final List<String> PROFILES = List.of("driving", "walking", "cycling");

    private final GeoProvider provider;
    private final RouteProvider router;
    private final JdbcClient jdbc;

    GeoController(GeoProvider provider, RouteProvider router, JdbcClient jdbc) {
        this.provider = provider;
        this.router = router;
        this.jdbc = jdbc;
    }

    private CityView city(String slug) {
        return jdbc.sql("SELECT slug, center_lat, center_lon, south, west, north, east FROM city WHERE slug = :s AND active AND south IS NOT NULL")
                .param("s", slug)
                .query((rs, n) -> new CityView(rs.getString("slug"), rs.getDouble("center_lat"), rs.getDouble("center_lon"),
                        rs.getDouble("south"), rs.getDouble("west"), rs.getDouble("north"), rs.getDouble("east")))
                .optional().orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "city_not_found", "City not found"));
    }

    private static String lang(String l) {
        if (!List.of("ru", "kk", "en").contains(l)) throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_language", "Unsupported language");
        return l;
    }

    private static PlaceView view(Place p) { return new PlaceView(p.label(), p.street(), p.latitude(), p.longitude()); }

    /** The map's starting point and bounds for a city. */
    @GetMapping("/city")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    CityView cityOf(@RequestParam(defaultValue = "almaty") String city) { return city(city.strip().toLowerCase()); }

    /** Active cities with a geo box, for the city selector; the default city (almaty) is listed first. */
    @GetMapping("/cities")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<CityListView> cities(@RequestParam(defaultValue = "ru") String lang) {
        String l = lang(lang);
        return jdbc.sql("SELECT slug, name_" + l + " FROM city WHERE active AND south IS NOT NULL ORDER BY (slug = 'almaty') DESC, slug")
                .query((rs, n) -> new CityListView(rs.getString("slug"), rs.getString("name_" + l)))
                .list();
    }

    @GetMapping("/search")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<PlaceView> search(@RequestParam String q, @RequestParam(defaultValue = "almaty") String city, @RequestParam(defaultValue = "ru") String lang) {
        String query = q.strip();
        if (query.length() < 3 || query.length() > 120) throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Query must be 3 to 120 characters");
        CityView c = city(city.strip().toLowerCase());
        return provider.search(query, new Area(c.south(), c.west(), c.north(), c.east()), lang(lang)).stream()
                .filter(p -> p.latitude() >= c.south() && p.latitude() <= c.north() && p.longitude() >= c.west() && p.longitude() <= c.east())
                .map(GeoController::view).toList();
    }

    /** The address at a point inside the city; 404 `address_not_found` when the point has none. */
    @GetMapping("/reverse")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    PlaceView reverse(@RequestParam double lat, @RequestParam double lon, @RequestParam(defaultValue = "almaty") String city,
                      @RequestParam(defaultValue = "ru") String lang) {
        CityView c = city(city.strip().toLowerCase());
        if (lat < c.south() || lat > c.north() || lon < c.west() || lon > c.east()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "address_outside_city", "The point is outside the city");
        }
        Place p = provider.reverse(lat, lon, lang(lang));
        if (p == null) throw new ApiException(HttpStatus.NOT_FOUND, "address_not_found", "No address at this point");
        return view(p);
    }

    /** Distance and drive time between two points inside the city (ETA for the customer and the specialist). */
    @GetMapping("/route")
    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_pro')")
    RouteView route(@RequestParam double fromLat, @RequestParam double fromLon,
                    @RequestParam double toLat, @RequestParam double toLon,
                    @RequestParam(defaultValue = "almaty") String city,
                    @RequestParam(defaultValue = "driving") String profile) {
        if (!PROFILES.contains(profile)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Unsupported route profile");
        }
        CityView c = city(city.strip().toLowerCase());
        if (fromLat < c.south() || fromLat > c.north() || fromLon < c.west() || fromLon > c.east()
                || toLat < c.south() || toLat > c.north() || toLon < c.west() || toLon > c.east()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "address_outside_city", "A point is outside the city");
        }
        Route r = router.route(fromLat, fromLon, toLat, toLon, profile);
        return new RouteView(r.distanceMeters(), r.durationSeconds(), r.profile());
    }
}
