package com.zangar.homeservices.geo.application;

import com.zangar.homeservices.shared.Defaults;
import com.zangar.homeservices.geo.application.GeoViews.CityListView;
import com.zangar.homeservices.geo.application.GeoViews.CityView;
import com.zangar.homeservices.geo.application.GeoViews.PlaceView;
import com.zangar.homeservices.geo.application.GeoViews.RouteView;
import com.zangar.homeservices.geo.domain.GeoProvider;
import com.zangar.homeservices.geo.domain.GeoProvider.Area;
import com.zangar.homeservices.geo.domain.GeoProvider.Place;
import com.zangar.homeservices.geo.domain.RouteProvider;
import com.zangar.homeservices.geo.domain.RouteProvider.Route;
import com.zangar.homeservices.geo.infrastructure.CityRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/** Address search, reverse lookup and routing for the order flow, limited to the box of the customer's city. */
@Service
public class GeoLookupService {
    private static final List<String> PROFILES = List.of("driving", "walking", "cycling");

    private final GeoProvider provider;
    private final RouteProvider router;
    private final CityRepository cities;

    GeoLookupService(GeoProvider provider, RouteProvider router, CityRepository cities) {
        this.provider = provider;
        this.router = router;
        this.cities = cities;
    }

    public CityView city(String slug) {
        return cities.find(slug)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "city_not_found", "City not found"));
    }

    private static String lang(String l) {
        if (!Defaults.LANGUAGES.contains(l)) throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_language", "Unsupported language");
        return l;
    }

    private static PlaceView view(Place p) { return new PlaceView(p.label(), p.street(), p.latitude(), p.longitude()); }

    public List<CityListView> cities(String lang) {
        return cities.list(lang(lang));
    }
    public List<PlaceView> search(String q, String city, String lang) {
        String query = q.strip();
        if (query.length() < 3 || query.length() > 120) throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Query must be 3 to 120 characters");
        CityView c = city(city.strip().toLowerCase());
        return provider.search(query, new Area(c.south(), c.west(), c.north(), c.east()), lang(lang)).stream()
                .filter(p -> p.latitude() >= c.south() && p.latitude() <= c.north() && p.longitude() >= c.west() && p.longitude() <= c.east())
                .map(GeoLookupService::view).toList();
    }

    public PlaceView reverse(double lat, double lon, String city, String lang) {
        CityView c = city(city.strip().toLowerCase());
        if (lat < c.south() || lat > c.north() || lon < c.west() || lon > c.east()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "address_outside_city", "The point is outside the city");
        }
        Place p = provider.reverse(lat, lon, lang(lang));
        if (p == null) throw new ApiException(HttpStatus.NOT_FOUND, "address_not_found", "No address at this point");
        return view(p);
    }

    public RouteView route(double fromLat, double fromLon, double toLat, double toLon, String city, String profile) {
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
