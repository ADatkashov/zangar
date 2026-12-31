package com.zangar.beauty;

import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.CopyOnWriteArrayList;
import org.springframework.test.context.DynamicPropertyRegistry;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;
import tools.jackson.databind.node.ArrayNode;
import tools.jackson.databind.node.ObjectNode;

/** Identity's token endpoint and platform-core, as far as this service sees them. Synthetic data only. */
final class PlatformStub {
    static final JsonMapper JSON = JsonMapper.builder().build();
    final List<JsonNode> received = new CopyOnWriteArrayList<>();
    /** Streams this service asked for. */
    final Set<String> read = ConcurrentHashMap.newKeySet();
    /** Reconciliation requests as received. */
    final List<JsonNode> compared = new CopyOnWriteArrayList<>();
    /** What the next comparison of a kind answers: {@code {"missing":[...],...}}. */
    final Map<String, String> answers = new ConcurrentHashMap<>();
    private final Map<String, List<ObjectNode>> streams = new ConcurrentHashMap<>();
    private final UUID epoch = UUID.randomUUID();
    private final HttpServer server;

    PlatformStub() {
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
            ObjectNode results = JSON.createObjectNode();
            ArrayNode list = results.putArray("results");
            for (JsonNode event : JSON.readTree(exchange.getRequestBody().readAllBytes()).get("events")) {
                received.add(event);
                list.addObject().put("eventId", event.get("eventId").asString()).put("status", "APPLIED")
                        .put("retryable", false);
            }
            answer(exchange, JSON.writeValueAsString(results));
        });
        server.createContext("/internal/v1/streams/", this::stream);
        server.createContext("/internal/v1/identity/reconciliation/", exchange -> {
            JsonNode request = JSON.readTree(exchange.getRequestBody().readAllBytes());
            compared.add(request);
            boolean choices = exchange.getRequestURI().getPath().endsWith("choices");
            String fallback = choices ? "{\"violations\":[],\"stricter\":[],\"unknown\":[],\"erased\":[]}"
                    : "{\"missing\":[],\"different\":[],\"extra\":[],\"erased\":[]}";
            String kind = choices ? "CHOICES" : request.get("kind").asString();
            String prepared = answers.remove(kind);
            answer(exchange, prepared == null ? fallback : prepared);
        });
        server.start();
    }

    /** Publishes the next state of an aggregate; a null payload is a tombstone. */
    synchronized void publish(String stream, String type, String id, String payload) {
        List<ObjectNode> changes = streams.computeIfAbsent(stream, s -> new ArrayList<>());
        long position = changes.isEmpty() ? 1 : changes.getLast().get("position").asLong() + 1;
        ObjectNode change = JSON.createObjectNode().put("position", position);
        ObjectNode event = change.putObject("event").put("eventId", UUID.randomUUID().toString())
                .put("source", "platform").put("type", stream.split("-")[0] + "." + type + ".state")
                .put("schemaVersion", 1).put("aggregateType", type).put("aggregateId", id).put("version", position)
                .put("occurredAt", Instant.now().toString()).put("deleted", payload == null);
        event.set("payload", JSON.readTree(payload == null ? "{}" : payload));
        changes.add(change);
    }

    /** Forgets an aggregate without a tombstone, as a platform restored from an older backup would. */
    synchronized void lose(String stream, String id) {
        streams.getOrDefault(stream, new ArrayList<>())
                .removeIf(change -> change.get("event").get("aggregateId").asString().equals(id));
    }

    private synchronized void stream(HttpExchange exchange) throws IOException {
        String stream = exchange.getRequestURI().getPath().split("/")[4];
        read.add(stream);
        long after = 0;
        for (String part : exchange.getRequestURI().getQuery().split("&")) {
            if (part.startsWith("after=")) {
                after = Long.parseLong(part.substring(6));
            }
        }
        List<ObjectNode> changes = streams.getOrDefault(stream, List.of());
        ObjectNode page = JSON.createObjectNode().put("epoch", epoch.toString()).put("head",
                changes.isEmpty() ? 0 : changes.getLast().get("position").asLong());
        ArrayNode list = page.putArray("changes");
        for (ObjectNode change : changes) {
            if (change.get("position").asLong() > after) {
                list.add(change);
            }
        }
        answer(exchange, JSON.writeValueAsString(page));
    }

    private static void answer(HttpExchange exchange, String body) throws IOException {
        byte[] bytes = body.getBytes(StandardCharsets.UTF_8);
        exchange.getResponseHeaders().add("Content-Type", "application/json");
        exchange.sendResponseHeaders(200, bytes.length);
        exchange.getResponseBody().write(bytes);
        exchange.close();
    }

    /** Switches the channel on; the scheduled jobs are parked so that a test drives them. */
    void configure(DynamicPropertyRegistry r) {
        configureChannel(r);
        r.add("zangar.global.identity.enabled", () -> "true");
        r.add("zangar.global.companies.enabled", () -> "true");
        r.add("zangar.global.cities.enabled", () -> "true");
    }

    /** The channel alone: only the central audit, the other parts stay off. */
    void configureChannel(DynamicPropertyRegistry r) {
        String base = "http://127.0.0.1:" + server.getAddress().getPort();
        r.add("zangar.global.enabled", () -> "true");
        r.add("zangar.global.url", () -> base);
        r.add("zangar.global.token-url", () -> base + "/token");
        r.add("zangar.global.client-id", () -> "beauty");
        r.add("zangar.global.client-secret", () -> "test-only");
        r.add("zangar.global.interval", () -> "PT1H");
        r.add("zangar.global.reconcile-interval", () -> "PT1H");
    }

    List<JsonNode> ofType(String type) {
        return received.stream().filter(e -> e.get("type").asString().equals(type)).toList();
    }

    JsonNode last(String type, String aggregateId) {
        return ofType(type).stream().filter(e -> e.get("aggregateId").asString().equals(aggregateId))
                .reduce((a, b) -> b).orElseThrow(() -> new AssertionError("no " + type + " received"));
    }
}
