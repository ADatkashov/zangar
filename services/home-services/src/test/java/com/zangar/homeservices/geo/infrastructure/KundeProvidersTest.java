package com.zangar.homeservices.geo.infrastructure;

import com.sun.net.httpserver.HttpServer;
import com.zangar.homeservices.geo.domain.GeoProvider;
import com.zangar.homeservices.geo.domain.RouteProvider;
import com.zangar.homeservices.web.ApiException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.json.JsonMapper;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

/** The KUNDE Maps adapters against a stub HTTP server speaking the kunde-maps API shapes. */
class KundeProvidersTest {

    private HttpServer stub(AtomicReference<String> seenPath, AtomicReference<String> seenQuery) throws Exception {
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/", exchange -> {
            seenPath.set(exchange.getRequestURI().getPath());
            seenQuery.set(exchange.getRequestURI().getRawQuery());
            String body = switch (exchange.getRequestURI().getPath()) {
                case "/v1/search" -> "{\"results\":[{\"name\":\"Сатпаева 24\",\"kind\":\"address\","
                        + "\"lat\":43.2366,\"lon\":76.9251,\"address\":\"Сатпаева 24, Алматы\",\"locality\":\"Алматы\"}]}";
                case "/v1/reverse" -> "{\"place\":{\"name\":\"Сатпаева 24\",\"kind\":\"address\","
                        + "\"lat\":43.2366,\"lon\":76.9251,\"locality\":\"Алматы\"}}";
                case "/v1/route" -> "{\"mode\":\"car\",\"distance_m\":3664,\"duration_s\":328}";
                default -> "{}";
            };
            int status = exchange.getRequestURI().getPath().equals("/v1/reverse")
                    && exchange.getRequestURI().getRawQuery().contains("lat=0.0") ? 404 : 200;
            byte[] bytes = (status == 200 ? body : "{\"error\":\"address_not_found\"}").getBytes(StandardCharsets.UTF_8);
            exchange.getResponseHeaders().set("Content-Type", "application/json");
            exchange.sendResponseHeaders(status, bytes.length);
            exchange.getResponseBody().write(bytes);
            exchange.close();
        });
        server.start();
        return server;
    }

    private String base(HttpServer server) {
        return "http://127.0.0.1:" + server.getAddress().getPort();
    }

    @Test void searchMapsNameLocalityAndAddress() throws Exception {
        AtomicReference<String> path = new AtomicReference<>(), query = new AtomicReference<>();
        HttpServer server = stub(path, query);
        try {
            KundeGeoProvider geo = new KundeGeoProvider(base(server), JsonMapper.builder().build());
            List<GeoProvider.Place> places = geo.search("Сатпаева 24", new GeoProvider.Area(43.12, 76.72, 43.42, 77.17), "ru");
            assertThat(path.get()).isEqualTo("/v1/search");
            assertThat(places).hasSize(1);
            assertThat(places.get(0).label()).isEqualTo("Сатпаева 24, Алматы");
            assertThat(places.get(0).street()).isEqualTo("Сатпаева 24, Алматы");
            assertThat(places.get(0).latitude()).isEqualTo(43.2366);
        } finally {
            server.stop(0);
        }
    }

    @Test void reverseMapsPlaceAnd404IsNull() throws Exception {
        AtomicReference<String> path = new AtomicReference<>(), query = new AtomicReference<>();
        HttpServer server = stub(path, query);
        try {
            KundeGeoProvider geo = new KundeGeoProvider(base(server), JsonMapper.builder().build());
            GeoProvider.Place place = geo.reverse(43.2366, 76.9251, "ru");
            assertThat(path.get()).isEqualTo("/v1/reverse");
            assertThat(place.street()).isEqualTo("Сатпаева 24");
            assertThat(geo.reverse(0.0, 0.0, "ru")).isNull();
        } finally {
            server.stop(0);
        }
    }

    @Test void routeMapsKundeValhallaAnswerAndModes() throws Exception {
        AtomicReference<String> path = new AtomicReference<>(), query = new AtomicReference<>();
        HttpServer server = stub(path, query);
        try {
            KundeRouteProvider router = new KundeRouteProvider(base(server), JsonMapper.builder().build());
            RouteProvider.Route route = router.route(43.2389, 76.8897, 43.2366, 76.9251, "walking");
            assertThat(path.get()).isEqualTo("/v1/route");
            assertThat(query.get()).contains("mode=foot");
            assertThat(route.distanceMeters()).isEqualTo(3664.0);
            assertThat(route.durationSeconds()).isEqualTo(328.0);
            assertThat(route.profile()).isEqualTo("walking");
        } finally {
            server.stop(0);
        }
    }

    @Test void upstreamFailureIs502() throws Exception {
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/", exchange -> {
            exchange.sendResponseHeaders(503, -1);
            exchange.close();
        });
        server.start();
        try {
            KundeGeoProvider geo = new KundeGeoProvider(base(server), JsonMapper.builder().build());
            assertThatThrownBy(() -> geo.search("Сатпаева", new GeoProvider.Area(43.12, 76.72, 43.42, 77.17), "ru"))
                    .isInstanceOfSatisfying(ApiException.class, e -> assertThat(e.status().value()).isEqualTo(502));
            KundeRouteProvider router = new KundeRouteProvider(base(server), JsonMapper.builder().build());
            assertThatThrownBy(() -> router.route(43.2389, 76.8897, 43.2366, 76.9251, "driving"))
                    .isInstanceOfSatisfying(ApiException.class, e -> assertThat(e.status().value()).isEqualTo(502));
        } finally {
            server.stop(0);
        }
    }
}
