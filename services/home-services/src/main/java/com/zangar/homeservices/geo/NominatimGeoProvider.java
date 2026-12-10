package com.zangar.homeservices.geo;

import com.zangar.homeservices.web.ApiException;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/**
 * OpenStreetMap Nominatim, the pragmatic open-data provider (MASTER_STRATEGY: ZANGAR Maps starts on open data). The public instance
 * allows at most one request per second and requires an identifying User-Agent, so calls are serialised, spaced and cached; for
 * production load a dedicated instance is configured with {@code zangar.geo.base-url}. Failures are reported as 502/503, never as empty results.
 */
@Component
class NominatimGeoProvider implements GeoProvider {
    private static final Logger log = LoggerFactory.getLogger(NominatimGeoProvider.class);
    private static final long MIN_GAP_MS = 1100;
    private static final int CACHE_SIZE = 500;
    private static final long CACHE_TTL_MS = 10 * 60_000L;

    private final String baseUrl;
    private final String userAgent;
    private final ObjectMapper json;
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(4)).build();
    private final Object gate = new Object();
    private long lastCall;

    private record Cached(long at, List<Place> places) {}

    private final Map<String, Cached> cache = new LinkedHashMap<>(64, 0.75f, true) {
        @Override protected boolean removeEldestEntry(Map.Entry<String, Cached> e) { return size() > CACHE_SIZE; }
    };

    NominatimGeoProvider(@Value("${zangar.geo.base-url:https://nominatim.openstreetmap.org}") String baseUrl,
                         @Value("${zangar.geo.user-agent:ZANGAR-HomeServices/1.0}") String userAgent, ObjectMapper json) {
        this.baseUrl = baseUrl.endsWith("/") ? baseUrl.substring(0, baseUrl.length() - 1) : baseUrl;
        this.userAgent = userAgent;
        this.json = json;
    }

    private static String enc(String s) { return URLEncoder.encode(s, StandardCharsets.UTF_8); }

    private static String lang(String l) { return switch (l) { case "kk" -> "kk,ru"; case "en" -> "en"; default -> "ru"; }; }

    @Override
    public List<Place> search(String query, Area area, String lang) {
        String url = baseUrl + "/search?format=jsonv2&addressdetails=1&limit=6&bounded=1&q=" + enc(query)
                + "&viewbox=" + area.west() + "," + area.north() + "," + area.east() + "," + area.south() + "&accept-language=" + enc(lang(lang));
        return cached(url);
    }

    @Override
    public Place reverse(double latitude, double longitude, String lang) {
        String url = baseUrl + "/reverse?format=jsonv2&addressdetails=1&zoom=18&lat=" + latitude + "&lon=" + longitude
                + "&accept-language=" + enc(lang(lang));
        List<Place> r = cached(url);
        return r.isEmpty() ? null : r.get(0);
    }

    private List<Place> cached(String url) {
        long now = System.currentTimeMillis();
        synchronized (cache) {
            Cached c = cache.get(url);
            if (c != null && now - c.at < CACHE_TTL_MS) return c.places;
        }
        List<Place> places = fetch(url);
        synchronized (cache) { cache.put(url, new Cached(now, places)); }
        return places;
    }

    private List<Place> fetch(String url) {
        JsonNode root;
        synchronized (gate) { // one request at a time, at least MIN_GAP_MS apart
            try {
                long wait = lastCall + MIN_GAP_MS - System.currentTimeMillis();
                if (wait > 0) Thread.sleep(wait);
                HttpResponse<String> res = http.send(HttpRequest.newBuilder(URI.create(url)).timeout(Duration.ofSeconds(6))
                        .header("User-Agent", userAgent).header("Accept", "application/json").GET().build(), HttpResponse.BodyHandlers.ofString());
                lastCall = System.currentTimeMillis();
                if (res.statusCode() != 200) {
                    log.warn("geocoder answered HTTP {}", res.statusCode());
                    throw new ApiException(HttpStatus.BAD_GATEWAY, "geocoder_unavailable", "Address search is unavailable");
                }
                root = json.readTree(res.body());
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
                throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "geocoder_unavailable", "Address search is unavailable");
            } catch (java.io.IOException | RuntimeException e) {
                if (e instanceof ApiException a) throw a;
                log.warn("geocoder call failed: {}", e.getClass().getSimpleName());
                throw new ApiException(HttpStatus.BAD_GATEWAY, "geocoder_unavailable", "Address search is unavailable");
            }
        }
        List<Place> out = new ArrayList<>();
        if (root.isArray()) root.forEach(n -> place(n, out));
        else if (root.isObject() && root.has("lat")) place(root, out);
        return out;
    }

    private static void place(JsonNode n, List<Place> out) {
        if (!n.has("lat") || !n.has("lon")) return;
        JsonNode a = n.path("address");
        String road = firstText(a, "road", "pedestrian", "footway", "residential", "suburb");
        String house = a.path("house_number").asString("");
        String street = road.isEmpty() ? "" : house.isEmpty() ? road : road + ", " + house;
        String label = n.path("display_name").asString("");
        if (street.isEmpty()) street = label.contains(",") ? label.substring(0, label.indexOf(',')) : label;
        if (street.isBlank()) return;
        if (street.length() > 200) street = street.substring(0, 200);
        out.add(new Place(label, street, n.path("lat").asDouble(), n.path("lon").asDouble()));
    }

    private static String firstText(JsonNode a, String... keys) {
        for (String k : keys) { String v = a.path(k).asString(""); if (!v.isBlank()) return v; }
        return "";
    }
}
