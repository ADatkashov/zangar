package com.zangar.homeservices.geo.infrastructure;

import com.zangar.homeservices.geo.domain.RouteProvider;
import com.zangar.homeservices.web.ApiException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.LinkedHashMap;
import java.util.Map;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/**
 * OpenStreetMap OSRM, the pragmatic open-data router (same provider family as the Nominatim geocoder). The public demo instance
 * is for development and light use; production load points {@code zangar.geo.router-url} at a self-hosted OSRM built from the
 * Kazakhstan extract. Failures are reported as 502, never as an empty route.
 */
class OsrmRouteProvider implements RouteProvider {
    private static final Logger log = LoggerFactory.getLogger(OsrmRouteProvider.class);
    private static final int CACHE_SIZE = 500;
    private static final long CACHE_TTL_MS = 5 * 60_000L;

    private final String baseUrl;
    private final ObjectMapper json;
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(4)).build();

    private record Cached(long at, Route route) {}

    private final Map<String, Cached> cache = new LinkedHashMap<>(64, 0.75f, true) {
        @Override protected boolean removeEldestEntry(Map.Entry<String, Cached> e) { return size() > CACHE_SIZE; }
    };

    OsrmRouteProvider(@Value("${zangar.geo.router-url:https://router.project-osrm.org}") String baseUrl, ObjectMapper json) {
        this.baseUrl = baseUrl.endsWith("/") ? baseUrl.substring(0, baseUrl.length() - 1) : baseUrl;
        this.json = json;
    }

    static ApiException unavailable() {
        return new ApiException(HttpStatus.BAD_GATEWAY, "router_unavailable", "Route is unavailable");
    }

    @Override
    public Route route(double fromLat, double fromLon, double toLat, double toLon, String profile) {
        String url = baseUrl + "/route/v1/" + profile + "/" + fromLon + "," + fromLat + ";" + toLon + "," + toLat
                + "?overview=false&steps=false";
        long now = System.currentTimeMillis();
        synchronized (cache) {
            Cached c = cache.get(url);
            if (c != null && now - c.at < CACHE_TTL_MS) return c.route;
        }
        Route route = fetch(url, profile);
        synchronized (cache) { cache.put(url, new Cached(now, route)); }
        return route;
    }

    private Route fetch(String url, String profile) {
        JsonNode root;
        try {
            HttpResponse<String> res = http.send(HttpRequest.newBuilder(URI.create(url))
                    .timeout(Duration.ofSeconds(6)).header("Accept", "application/json").GET().build(),
                    HttpResponse.BodyHandlers.ofString());
            if (res.statusCode() != 200) {
                log.warn("router answered HTTP {}", res.statusCode());
                throw unavailable();
            }
            root = json.readTree(res.body());
        } catch (ApiException e) {
            throw e;
        } catch (Exception e) {
            log.warn("router call failed: {}", e.getClass().getSimpleName());
            throw unavailable();
        }
        JsonNode first = root.path("routes").path(0);
        if (!"Ok".equals(root.path("code").asString("")) || !first.has("distance") || !first.has("duration")) {
            throw unavailable();
        }
        return new Route(first.path("distance").asDouble(), first.path("duration").asDouble(), profile);
    }
}
