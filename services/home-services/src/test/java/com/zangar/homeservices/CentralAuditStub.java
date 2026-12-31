package com.zangar.homeservices;

import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.concurrent.CopyOnWriteArrayList;
import org.springframework.test.context.DynamicPropertyRegistry;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;
import tools.jackson.databind.node.ArrayNode;
import tools.jackson.databind.node.ObjectNode;

/** Identity's token endpoint and the inbound endpoint of platform-core, as far as the sender sees them. */
final class CentralAuditStub {
    static final JsonMapper JSON = JsonMapper.builder().build();
    final List<JsonNode> received = new CopyOnWriteArrayList<>();
    final List<String> authorizations = new CopyOnWriteArrayList<>();
    volatile boolean refuse;
    private final HttpServer server;

    CentralAuditStub() {
        try {
            server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        } catch (IOException e) {
            throw new IllegalStateException(e);
        }
        server.createContext("/token", exchange -> {
            exchange.getRequestBody().readAllBytes();
            answer(exchange, "{\"access_token\":\"stub-token\",\"expires_in\":300}");
        });
        server.createContext("/internal/v1/events", exchange -> {
            authorizations.add(exchange.getRequestHeaders().getFirst("Authorization"));
            ObjectNode results = JSON.createObjectNode();
            ArrayNode list = results.putArray("results");
            for (JsonNode event : JSON.readTree(exchange.getRequestBody().readAllBytes()).get("events")) {
                received.add(event);
                ObjectNode result = list.addObject().put("eventId", event.get("eventId").asString())
                        .put("status", refuse ? "REJECTED" : "APPLIED").put("retryable", false);
                if (refuse) result.put("code", "invalid_payload");
            }
            answer(exchange, JSON.writeValueAsString(results));
        });
        server.start();
    }

    private static void answer(com.sun.net.httpserver.HttpExchange exchange, String body) throws IOException {
        byte[] bytes = body.getBytes(StandardCharsets.UTF_8);
        exchange.getResponseHeaders().add("Content-Type", "application/json");
        exchange.sendResponseHeaders(200, bytes.length);
        exchange.getResponseBody().write(bytes);
        exchange.close();
    }

    void configure(DynamicPropertyRegistry r) {
        String base = "http://127.0.0.1:" + server.getAddress().getPort();
        r.add("zangar.global.enabled", () -> "true");
        r.add("zangar.global.url", () -> base);
        r.add("zangar.global.token-url", () -> base + "/token");
        r.add("zangar.global.client-id", () -> "home");
        r.add("zangar.global.client-secret", () -> "test-only");
        r.add("zangar.global.relay-interval", () -> "PT1H");
    }

    JsonNode ofType(String type) {
        return received.stream().filter(e -> e.get("type").asString().equals(type)).findFirst().orElseThrow();
    }
}
