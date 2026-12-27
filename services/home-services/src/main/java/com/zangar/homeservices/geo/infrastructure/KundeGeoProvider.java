package com.zangar.homeservices.geo.infrastructure;

import com.zangar.homeservices.geo.domain.GeoProvider;
import com.zangar.homeservices.web.ApiException;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/**
 * The owner's KUNDE Maps platform (ADatkashov/kunde-maps) Search API behind the same {@link GeoProvider} seam:
 * `GET /v1/search` for forward search and `GET /v1/reverse` for the address at a point. Selected by setting
 * {@code zangar.geo.kunde-search-url} (see ADR-010); without it the public-Nominatim provider is active and
 * this bean does not exist. Failures are 502, never empty results; a 404 from reverse means "nothing known
 * at this point" and returns null, exactly like the Nominatim provider.
 */
class KundeGeoProvider implements GeoProvider {
    private static final Logger log = LoggerFactory.getLogger(KundeGeoProvider.class);

    private final String baseUrl;
    private final ObjectMapper json;
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build();

    KundeGeoProvider(@Value("${zangar.geo.kunde-search-url}") String baseUrl, ObjectMapper json) {
        this.baseUrl = baseUrl.endsWith("/") ? baseUrl.substring(0, baseUrl.length() - 1) : baseUrl;
        this.json = json;
    }

    static ApiException unavailable() {
        return new ApiException(HttpStatus.BAD_GATEWAY, "geocoder_unavailable", "Address search is unavailable");
    }

    private static String enc(String s) { return URLEncoder.encode(s, StandardCharsets.UTF_8); }

    private JsonNode get(String url) {
        try {
            HttpResponse<String> res = http.send(HttpRequest.newBuilder(URI.create(url))
                    .timeout(Duration.ofSeconds(35)).header("Accept", "application/json").GET().build(),
                    HttpResponse.BodyHandlers.ofString());
            if (res.statusCode() == 404) return null;
            if (res.statusCode() != 200) {
                log.warn("kunde maps answered HTTP {}", res.statusCode());
                throw unavailable();
            }
            return json.readTree(res.body());
        } catch (ApiException e) {
            throw e;
        } catch (Exception e) {
            log.warn("kunde maps call failed: {}", e.getClass().getSimpleName());
            throw unavailable();
        }
    }

    @Override
    public List<Place> search(String query, Area area, String lang) {
        double centerLat = (area.south() + area.north()) / 2;
        double centerLon = (area.west() + area.east()) / 2;
        String url = baseUrl + "/v1/search?q=" + enc(query) + "&lang=" + enc(lang)
                + "&lat=" + centerLat + "&lon=" + centerLon + "&limit=10";
        JsonNode root = get(url);
        List<Place> out = new ArrayList<>();
        if (root != null && root.has("results")) root.get("results").forEach(n -> place(n, out));
        return out;
    }

    @Override
    public Place reverse(double latitude, double longitude, String lang) {
        String url = baseUrl + "/v1/reverse?lat=" + latitude + "&lon=" + longitude + "&lang=" + enc(lang);
        JsonNode root = get(url);
        if (root == null) return null;
        List<Place> out = new ArrayList<>();
        place(root.path("place"), out);
        return out.isEmpty() ? null : out.get(0);
    }

    private static void place(JsonNode n, List<Place> out) {
        if (n == null || !n.has("lat") || !n.has("lon")) return;
        String name = n.path("name").asString("");
        if (name.isBlank()) return;
        String locality = n.path("locality").asString("");
        String label = locality.isBlank() ? name : name + ", " + locality;
        String address = n.path("address").asString("");
        String street = address.isBlank() ? name : address;
        if (street.length() > 200) street = street.substring(0, 200);
        out.add(new Place(label, street, n.path("lat").asDouble(), n.path("lon").asDouble()));
    }
}
