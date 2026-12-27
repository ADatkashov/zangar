package com.zangar.homeservices.geo.infrastructure;

import com.zangar.homeservices.geo.domain.RouteProvider;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import tools.jackson.databind.JsonNode;

/**
 * The owner's KUNDE Maps Routing API (Valhalla behind `GET /v1/route`) behind the same {@link RouteProvider}
 * seam as the OSRM provider. Selected by setting {@code zangar.geo.kunde-routing-url} (see ADR-010); without
 * it the OSRM provider is active and this bean does not exist. Profiles map driving→car, walking→foot,
 * cycling→bike. Failures are 502 `router_unavailable`, never an invented route.
 */
class KundeRouteProvider implements RouteProvider {
    private static final Logger log = LoggerFactory.getLogger(KundeRouteProvider.class);

    private final String baseUrl;
    private final tools.jackson.databind.ObjectMapper json;
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build();

    KundeRouteProvider(@Value("${zangar.geo.kunde-routing-url}") String baseUrl,
                       tools.jackson.databind.ObjectMapper json) {
        this.baseUrl = baseUrl.endsWith("/") ? baseUrl.substring(0, baseUrl.length() - 1) : baseUrl;
        this.json = json;
    }

    private static String mode(String profile) {
        return switch (profile) {
            case "walking" -> "foot";
            case "cycling" -> "bike";
            default -> "car";
        };
    }

    @Override
    public Route route(double fromLat, double fromLon, double toLat, double toLon, String profile) {
        String url = baseUrl + "/v1/route?from=" + fromLat + "," + fromLon
                + "&to=" + toLat + "," + toLon + "&mode=" + mode(profile) + "&lang=ru";
        JsonNode root;
        try {
            HttpResponse<String> res = http.send(HttpRequest.newBuilder(URI.create(url))
                    .timeout(Duration.ofSeconds(35)).header("Accept", "application/json").GET().build(),
                    HttpResponse.BodyHandlers.ofString());
            if (res.statusCode() != 200) {
                log.warn("kunde routing answered HTTP {}", res.statusCode());
                throw OsrmRouteProvider.unavailable();
            }
            root = json.readTree(res.body());
        } catch (com.zangar.homeservices.web.ApiException e) {
            throw e;
        } catch (Exception e) {
            log.warn("kunde routing call failed: {}", e.getClass().getSimpleName());
            throw OsrmRouteProvider.unavailable();
        }
        if (!root.has("distance_m") || !root.has("duration_s")) throw OsrmRouteProvider.unavailable();
        return new Route(root.path("distance_m").asDouble(), root.path("duration_s").asDouble(), profile);
    }
}
