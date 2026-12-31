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

/** Identity's token endpoint and platform-core's internal endpoints, as far as Home sees them. */
final class CentralAuditStub {
    static final JsonMapper JSON = JsonMapper.builder().build();
    final List<JsonNode> received = new CopyOnWriteArrayList<>();
    final List<String> authorizations = new CopyOnWriteArrayList<>();
    volatile boolean refuse;
    /** Published streams, in position order. */
    final java.util.Map<String, List<ObjectNode>> streams = new java.util.concurrent.ConcurrentHashMap<>();
    final java.util.UUID epoch = java.util.UUID.randomUUID();
    /** Every record sent for reconciliation is answered as missing. */
    volatile boolean missing;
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
        server.createContext("/internal/v1/streams/", exchange -> {
            String[] path = exchange.getRequestURI().getPath().split("/");
            long after = Long.parseLong(exchange.getRequestURI().getQuery().replaceAll(".*after=(\\d+).*", "$1"));
            List<ObjectNode> all = streams.getOrDefault(path[4], List.of());
            ObjectNode page = JSON.createObjectNode().put("epoch", epoch.toString()).put("head", all.size());
            ArrayNode changes = page.putArray("changes");
            for (int i = (int) after; i < all.size(); i++) {
                changes.addObject().put("position", i + 1).set("event", all.get(i));
            }
            answer(exchange, JSON.writeValueAsString(page));
        });
        server.createContext("/internal/v1/identity/reconciliation/", exchange -> {
            JsonNode body = JSON.readTree(exchange.getRequestBody().readAllBytes());
            ObjectNode diff = JSON.createObjectNode();
            if (exchange.getRequestURI().getPath().endsWith("records")) {
                ArrayNode ids = diff.putArray("missing");
                if (missing) body.get("entries").forEach(e -> ids.add(e.get("id").asString()));
                diff.putArray("different");
                diff.putArray("extra");
            } else {
                ArrayNode unknown = diff.putArray("unknown");
                if (missing) for (int i = 0; i < body.get("choices").size(); i++) unknown.add(i);
                diff.putArray("violations");
                diff.putArray("stricter");
            }
            diff.putArray("erased");
            answer(exchange, JSON.writeValueAsString(diff));
        });
        server.start();
    }

    /** Appends a state to a stream, as platform-core publishes it; a null payload is a tombstone. */
    void publish(String stream, String aggregate, String id, String payload) {
        List<ObjectNode> all = streams.computeIfAbsent(stream, s -> new CopyOnWriteArrayList<>());
        ObjectNode event = JSON.createObjectNode().put("eventId", java.util.UUID.randomUUID().toString())
                .put("source", "platform").put("type", "identity." + aggregate + ".state").put("schemaVersion", 1)
                .put("aggregateType", aggregate).put("aggregateId", id).put("version", all.size() + 1)
                .put("occurredAt", java.time.Instant.now().toString()).put("deleted", payload == null);
        event.set("payload", payload == null ? JSON.createObjectNode() : JSON.readTree(payload));
        all.add(event);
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

    List<JsonNode> allOfType(String type) {
        return received.stream().filter(e -> e.get("type").asString().equals(type)).toList();
    }

    void identity(DynamicPropertyRegistry r) {
        configure(r);
        r.add("zangar.global.identity.enabled", () -> "true");
        for (String interval : List.of("pull", "erasure", "backfill", "reconcile")) {
            r.add("zangar.global." + interval + "-interval", () -> "PT1H");
        }
    }

    JsonNode ofType(String type) {
        return received.stream().filter(e -> e.get("type").asString().equals(type)).findFirst().orElseThrow();
    }
}
