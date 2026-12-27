package com.zangar.homeservices.geo.api.shared;

import com.zangar.homeservices.shared.Defaults;
import com.zangar.homeservices.geo.application.GeoLookupService;
import com.zangar.homeservices.geo.application.GeoViews.CityListView;
import com.zangar.homeservices.geo.application.GeoViews.CityView;
import com.zangar.homeservices.geo.application.GeoViews.PlaceView;
import com.zangar.homeservices.geo.application.GeoViews.RouteView;
import java.util.List;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

/** Address search, reverse lookup and routing for the order flow (guests, customers and specialists). */
@RestController
@RequestMapping("/api/v1/me/geo")
class GeoController {
    private final GeoLookupService geo;

    GeoController(GeoLookupService geo) {
        this.geo = geo;
    }

    /** The map's starting point and bounds for a city. */
    @GetMapping("/city")
    CityView cityOf(@RequestParam(defaultValue = Defaults.CITY) String city) { return geo.city(city.strip().toLowerCase()); }

    /** Active cities with a geo box, for the city selector; the default city (almaty) is listed first. */
    @GetMapping("/cities")
    List<CityListView> cities(@RequestParam(defaultValue = "ru") String lang) {
        return geo.cities(lang);
    }

    @GetMapping("/search")
    List<PlaceView> search(@RequestParam String q, @RequestParam(defaultValue = Defaults.CITY) String city, @RequestParam(defaultValue = "ru") String lang) {
        return geo.search(q, city, lang);
    }

    /** The address at a point inside the city; 404 `address_not_found` when the point has none. */
    @GetMapping("/reverse")
    PlaceView reverse(@RequestParam double lat, @RequestParam double lon, @RequestParam(defaultValue = Defaults.CITY) String city,
                      @RequestParam(defaultValue = "ru") String lang) {
        return geo.reverse(lat, lon, city, lang);
    }

    /** Distance and drive time between two points inside the city (ETA for the customer and the specialist). */
    @GetMapping("/route")
    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_pro')")
    RouteView route(@RequestParam double fromLat, @RequestParam double fromLon,
                    @RequestParam double toLat, @RequestParam double toLon,
                    @RequestParam(defaultValue = Defaults.CITY) String city,
                    @RequestParam(defaultValue = "driving") String profile) {
        return geo.route(fromLat, fromLon, toLat, toLon, city, profile);
    }
}
