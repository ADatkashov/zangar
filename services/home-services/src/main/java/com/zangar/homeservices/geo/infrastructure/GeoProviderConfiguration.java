package com.zangar.homeservices.geo.infrastructure;

import com.zangar.homeservices.geo.domain.GeoProvider;
import com.zangar.homeservices.geo.domain.RouteProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.env.Environment;
import tools.jackson.databind.ObjectMapper;

/**
 * Exactly one {@link GeoProvider} and one {@link RouteProvider} exist, chosen by configuration (ADR-010):
 * a non-blank {@code zangar.geo.kunde-search-url} / {@code zangar.geo.kunde-routing-url} selects the owner's
 * KUNDE Maps platform; absent or blank keeps the public-OSM providers (Nominatim/OSRM demo, DEV only).
 * Deterministic by construction — no conditional-bean ordering involved.
 */
@Configuration
class GeoProviderConfiguration {

    @Bean
    GeoProvider geoProvider(Environment env, ObjectMapper json,
                            @Value("${zangar.geo.base-url:https://nominatim.openstreetmap.org}") String nominatimUrl,
                            @Value("${zangar.geo.user-agent:ZANGAR-HomeServices/1.0}") String userAgent) {
        String kunde = env.getProperty("zangar.geo.kunde-search-url");
        if (kunde != null && !kunde.isBlank()) return new KundeGeoProvider(kunde.strip(), json);
        return new NominatimGeoProvider(nominatimUrl, userAgent, json);
    }

    @Bean
    RouteProvider routeProvider(Environment env, ObjectMapper json,
                                @Value("${zangar.geo.router-url:https://router.project-osrm.org}") String routerUrl) {
        String kunde = env.getProperty("zangar.geo.kunde-routing-url");
        if (kunde != null && !kunde.isBlank()) return new KundeRouteProvider(kunde.strip(), json);
        return new OsrmRouteProvider(routerUrl, json);
    }
}
