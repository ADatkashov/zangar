package com.zangar.homeservices;

import java.lang.reflect.Type;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.List;
import java.util.concurrent.BlockingQueue;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.TimeUnit;
import org.springframework.messaging.converter.SimpleMessageConverter;
import org.springframework.messaging.simp.stomp.StompFrameHandler;
import org.springframework.messaging.simp.stomp.StompHeaders;
import org.springframework.messaging.simp.stomp.StompSession;
import org.springframework.messaging.simp.stomp.StompSessionHandlerAdapter;
import org.springframework.security.oauth2.jwt.BadJwtException;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.web.socket.WebSocketHttpHeaders;
import org.springframework.web.socket.client.standard.StandardWebSocketClient;
import org.springframework.web.socket.messaging.WebSocketStompClient;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;

/** A real STOMP client over a real socket, with tokens the test decoder understands. */
final class StompProbe implements AutoCloseable {
    /** token = subject;azp;roles;lifetimeSeconds. Signature checks are covered by the decoder tests. */
    static String token(String subject, String app, String roles, int lifetimeSeconds) {
        return subject + ";zangar-" + app + ";" + roles + ";" + lifetimeSeconds;
    }

    static String token(String subject, String app, String roles) { return token(subject, app, roles, 300); }

    static JwtDecoder decoder() {
        return value -> {
            String[] p = value.split(";");
            if (p.length != 4) throw new BadJwtException("bad");
            boolean control = p[1].startsWith("zangar-control");
            return Jwt.withTokenValue(value).header("alg", "RS256").subject(p[0]).claim("azp", p[1])
                    .claim("roles", List.of(p[2].split(",")))
                    .audience(control ? List.of("zangar-api", "zangar-control-api") : List.of("zangar-api"))
                    .issuedAt(Instant.now().minusSeconds(1)).expiresAt(Instant.now().plusSeconds(Integer.parseInt(p[3]))).build();
        };
    }

    private final BlockingQueue<JsonNode> received = new LinkedBlockingQueue<>();
    final CompletableFuture<String> closed = new CompletableFuture<>();
    private final WebSocketStompClient client = new WebSocketStompClient(new StandardWebSocketClient());
    private StompSession session;

    static StompProbe connect(int port, String token) throws Exception {
        StompProbe probe = new StompProbe();
        probe.open(port, token);
        return probe;
    }

    /** Connected, subscribed and told to go: nothing committed from now on can be missed. */
    static StompProbe live(int port, String token) throws Exception {
        StompProbe probe = connect(port, token);
        probe.subscribe("/user/queue/events");
        JsonNode ready = probe.next();
        assertThat(ready).as("ready").isNotNull();
        assertThat(ready.get("action").asString()).isEqualTo("ready");
        return probe;
    }

    private void open(int port, String token) throws Exception {
        client.setMessageConverter(new SimpleMessageConverter());
        StompHeaders connect = new StompHeaders();
        if (token != null) connect.add("Authorization", "Bearer " + token);
        var connecting = client.connectAsync("ws://localhost:" + port + "/ws", new WebSocketHttpHeaders(), connect,
                new StompSessionHandlerAdapter() {
                    @Override public Type getPayloadType(StompHeaders headers) { return byte[].class; }

                    @Override public void handleFrame(StompHeaders headers, Object payload) {
                        closed.complete(headers.getFirst("message"));
                    }
                    @Override public void handleTransportError(StompSession s, Throwable ex) {
                        closed.complete("transport");
                    }
                });
        // A refused CONNECT never completes the future: wait for whichever comes first.
        CompletableFuture.anyOf(connecting.handle((s, e) -> s), closed).get(10, TimeUnit.SECONDS);
        session = connecting.isDone() && !connecting.isCompletedExceptionally() ? connecting.getNow(null) : null;
        if (connecting.isCompletedExceptionally()) closed.complete("transport");
    }

    void subscribe(String destination) {
        session.subscribe(destination, new StompFrameHandler() {
            @Override public Type getPayloadType(StompHeaders headers) { return byte[].class; }

            @Override public void handleFrame(StompHeaders headers, Object payload) {
                received.add(BookingApiTest.JSON.readTree(new String((byte[]) payload, StandardCharsets.UTF_8)));
            }
        });
    }

    void send(String destination, String token) {
        StompHeaders headers = new StompHeaders();
        headers.setDestination(destination);
        if (token != null) headers.add("Authorization", "Bearer " + token);
        session.send(headers, new byte[0]);
    }

    JsonNode next() throws InterruptedException { return received.poll(10, TimeUnit.SECONDS); }

    /** The next signal of the topic, skipping others. */
    JsonNode next(String topic) throws InterruptedException {
        for (JsonNode n = next(); n != null; n = next()) if (topic.equals(n.get("topic").asString())) return n;
        return null;
    }

    /** The first order signal of this booking, skipping late signals of orders created while the test was set up. */
    JsonNode nextOrder(String bookingId) throws InterruptedException {
        for (JsonNode n = next("order"); n != null; n = next("order")) if (n.has("bookingId") && bookingId.equals(n.get("bookingId").asString())) return n;
        return null;
    }

    /** True when nothing about the order arrives for a while. */
    boolean silentAbout(String bookingId) throws InterruptedException {
        for (JsonNode n = received.poll(1500, TimeUnit.MILLISECONDS); n != null; n = received.poll(200, TimeUnit.MILLISECONDS)) {
            if (n.has("bookingId") && bookingId.equals(n.get("bookingId").asString())) return false;
        }
        return true;
    }

    String closedWith() throws Exception { return closed.get(10, TimeUnit.SECONDS); }

    @Override public void close() {
        try {
            if (session != null && session.isConnected()) session.disconnect();
        } catch (org.springframework.messaging.MessagingException | IllegalStateException alreadyClosed) {
            // The server closed it first.
        }
        client.stop();
    }
}
