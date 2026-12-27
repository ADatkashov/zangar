package com.zangar.homeservices.geo.infrastructure;

import com.sun.net.httpserver.HttpServer;
import com.zangar.homeservices.geo.domain.RouteProvider;
import com.zangar.homeservices.web.ApiException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.json.JsonMapper;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

/** The OSRM provider against a stub HTTP server: a real OSRM-shaped answer is parsed, failures become 502, never an empty route. */
class OsrmRouteProviderTest {

    private HttpServer stub(int status, String body) throws Exception {
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/route/v1/driving/", exchange -> {
            byte[] bytes = body.getBytes(StandardCharsets.UTF_8);
            exchange.getResponseHeaders().set("Content-Type", "application/json");
            exchange.sendResponseHeaders(status, bytes.length);
            exchange.getResponseBody().write(bytes);
            exchange.close();
        });
        server.start();
        return server;
    }

    private OsrmRouteProvider provider(HttpServer server) {
        return new OsrmRouteProvider("http://127.0.0.1:" + server.getAddress().getPort(), JsonMapper.builder().build());
    }

    @Test void parsesDistanceAndDuration() throws Exception {
        HttpServer server = stub(200, """
                {"code":"Ok","routes":[{"distance":3662.4,"duration":318.2,"geometry":""}]}
                """);
        try {
            RouteProvider.Route route = provider(server).route(43.2389, 76.8897, 43.2366, 76.9251, "driving");
            assertThat(route.distanceMeters()).isEqualTo(3662.4);
            assertThat(route.durationSeconds()).isEqualTo(318.2);
            assertThat(route.profile()).isEqualTo("driving");
        } finally {
            server.stop(0);
        }
    }

    @Test void upstreamFailureIs502NotAnEmptyRoute() throws Exception {
        HttpServer server = stub(503, "busy");
        try {
            assertThatThrownBy(() -> provider(server).route(43.2389, 76.8897, 43.2366, 76.9251, "driving"))
                    .isInstanceOfSatisfying(ApiException.class,
                            e -> assertThat(e.status().value()).isEqualTo(502));
        } finally {
            server.stop(0);
        }
    }

    @Test void noRouteAnswerIs502() throws Exception {
        HttpServer server = stub(200, """
                {"code":"NoRoute","routes":[]}
                """);
        try {
            assertThatThrownBy(() -> provider(server).route(43.2389, 76.8897, 43.2366, 76.9251, "driving"))
                    .isInstanceOfSatisfying(ApiException.class,
                            e -> assertThat(e.status().value()).isEqualTo(502));
        } finally {
            server.stop(0);
        }
    }
}
