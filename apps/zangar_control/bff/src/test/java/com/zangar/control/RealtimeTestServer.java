package com.zangar.control;

import static org.assertj.core.api.Assertions.assertThat;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.Filter;
import java.io.IOException;
import java.net.ServerSocket;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.net.http.WebSocket;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.CompletionStage;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.TimeUnit;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.client.OAuth2AuthorizedClient;
import org.springframework.security.oauth2.client.authentication.OAuth2AuthenticationToken;
import org.springframework.security.oauth2.client.registration.ClientRegistrationRepository;
import org.springframework.security.oauth2.client.web.OAuth2AuthorizedClientRepository;
import org.springframework.security.oauth2.core.OAuth2AccessToken;
import org.springframework.security.oauth2.core.OAuth2RefreshToken;
import org.springframework.security.oauth2.core.user.DefaultOAuth2User;
import org.springframework.security.web.context.HttpSessionSecurityContextRepository;
import org.springframework.web.socket.CloseStatus;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketSession;
import org.springframework.web.socket.config.annotation.WebSocketConfigurer;
import org.springframework.web.socket.handler.TextWebSocketHandler;

/** A stand-in Home Services socket, a sign-in shortcut and a browser. Test classpath only. */
@TestConfiguration
class RealtimeTestServer {
    private final HttpClient http = HttpClient.newHttpClient();
    private final String base;

    RealtimeTestServer() {
        this(0);
    }

    RealtimeTestServer(int port) {
        this.base = "127.0.0.1:" + port;
    }

    static int freePort() {
        try (ServerSocket socket = new ServerSocket(0)) {
            return socket.getLocalPort();
        } catch (IOException e) {
            throw new IllegalStateException(e);
        }
    }

    static OAuth2AccessToken token(String value) {
        return new OAuth2AccessToken(OAuth2AccessToken.TokenType.BEARER, value, Instant.now(), Instant.now().plusSeconds(300));
    }

    @Bean FakeUpstream fakeUpstream() {
        return new FakeUpstream();
    }

    @Bean WebSocketConfigurer fakeUpstreamEndpoint(FakeUpstream upstream) {
        return registry -> registry.addHandler(upstream, "/fake-upstream");
    }

    /** Signs a session in the way the OIDC callback leaves it, without an identity provider. */
    @Bean Filter testSignIn(ClientRegistrationRepository registrations, OAuth2AuthorizedClientRepository clients) {
        return (servletRequest, servletResponse, chain) -> {
            var request = (HttpServletRequest) servletRequest;
            var response = (HttpServletResponse) servletResponse;
            if (!"/test-sign-in".equals(request.getRequestURI())) {
                chain.doFilter(request, response);
                return;
            }
            var authorities = List.of(new SimpleGrantedAuthority("OIDC_USER"));
            var user = new DefaultOAuth2User(authorities, Map.of("sub", "operator"), "sub");
            var authentication = new OAuth2AuthenticationToken(user, authorities, "control");
            var context = SecurityContextHolder.createEmptyContext();
            context.setAuthentication(authentication);
            new HttpSessionSecurityContextRepository().saveContext(context, request, response);
            clients.saveAuthorizedClient(new OAuth2AuthorizedClient(registrations.findByRegistrationId("control"),
                    "operator", token(request.getParameter("access")), new OAuth2RefreshToken("refresh", Instant.now())),
                    authentication, request, response);
        };
    }

    /** Signs in and returns the session cookie. */
    String login(String access) throws Exception {
        var response = http.send(HttpRequest.newBuilder(URI.create("http://" + base + "/test-sign-in?access=" + access))
                .build(), HttpResponse.BodyHandlers.discarding());
        return response.headers().firstValue("set-cookie").orElseThrow().split(";")[0];
    }

    void logout(String cookie) throws Exception {
        var session = http.send(HttpRequest.newBuilder(URI.create("http://" + base + "/control/session"))
                .header("Cookie", cookie).build(), HttpResponse.BodyHandlers.discarding());
        var response = http.send(HttpRequest.newBuilder(URI.create("http://" + base + "/logout"))
                .header("Cookie", cookie).header("X-CSRF-TOKEN", session.headers().firstValue("x-csrf-token").orElseThrow())
                .POST(HttpRequest.BodyPublishers.noBody()).build(), HttpResponse.BodyHandlers.discarding());
        assertThat(response.statusCode()).isEqualTo(204);
    }

    Browser socket(String cookie, String origin) throws Exception {
        var browser = new Browser();
        var builder = http.newWebSocketBuilder();
        if (cookie != null) builder.header("Cookie", cookie);
        if (origin != null) builder.header("Origin", origin);
        browser.socket = builder.buildAsync(URI.create("ws://" + base + "/ws"), browser).get(10, TimeUnit.SECONDS);
        return browser;
    }

    static final class Browser implements WebSocket.Listener {
        private final LinkedBlockingQueue<String> messages = new LinkedBlockingQueue<>();
        private final CompletableFuture<Integer> closed = new CompletableFuture<>();
        private final StringBuilder partial = new StringBuilder();
        private WebSocket socket;

        WebSocket socket() { return socket; }

        void send(String frame) throws Exception {
            socket.sendText(frame, true).get(5, TimeUnit.SECONDS);
        }

        String next() throws InterruptedException {
            String message = messages.poll(10, TimeUnit.SECONDS);
            assertThat(message).as("message to the browser").isNotNull();
            return message;
        }

        int awaitClosed() throws Exception {
            return closed.get(10, TimeUnit.SECONDS);
        }

        boolean isClosed() { return closed.isDone(); }

        void close() throws Exception {
            socket.sendClose(WebSocket.NORMAL_CLOSURE, "").get(5, TimeUnit.SECONDS);
        }

        void abort() { socket.abort(); }

        @Override
        public CompletionStage<?> onText(WebSocket ws, CharSequence data, boolean last) {
            partial.append(data);
            if (last) {
                messages.add(partial.toString());
                partial.setLength(0);
            }
            ws.request(1);
            return null;
        }

        @Override
        public CompletionStage<?> onClose(WebSocket ws, int statusCode, String reason) {
            closed.complete(statusCode);
            return null;
        }

        @Override
        public void onError(WebSocket ws, Throwable error) {
            closed.complete(-1);
        }
    }

    /** Records what the BFF sends and answers CONNECT like the STOMP broker. */
    static class FakeUpstream extends TextWebSocketHandler {
        private final LinkedBlockingQueue<String> frames = new LinkedBlockingQueue<>();
        private final LinkedBlockingQueue<String> closures = new LinkedBlockingQueue<>();
        private final List<WebSocketSession> sessions = new ArrayList<>();
        private volatile String origin;
        private volatile int openedCount;

        synchronized void reset() {
            sessions.clear();
            frames.clear();
            closures.clear();
            openedCount = 0;
        }

        String origin() { return origin; }

        int opened() { return openedCount; }

        String next() throws InterruptedException {
            String frame = frames.poll(10, TimeUnit.SECONDS);
            assertThat(frame).as("frame to the upstream").isNotNull();
            return frame;
        }

        List<String> drain() {
            List<String> all = new ArrayList<>();
            frames.drainTo(all);
            return all;
        }

        void awaitClosed() throws InterruptedException {
            assertThat(closures.poll(10, TimeUnit.SECONDS)).as("upstream socket closed").isNotNull();
        }

        synchronized void push(String frame) throws IOException {
            sessions.get(sessions.size() - 1).sendMessage(new TextMessage(frame));
        }

        synchronized void disconnect() throws IOException {
            sessions.get(sessions.size() - 1).close();
        }

        @Override
        public synchronized void afterConnectionEstablished(WebSocketSession session) {
            origin = session.getHandshakeHeaders().getOrigin();
            sessions.add(session);
            openedCount++;
        }

        @Override
        protected void handleTextMessage(WebSocketSession session, TextMessage message) throws Exception {
            frames.add(message.getPayload());
            if (message.getPayload().startsWith("CONNECT\n")) {
                session.sendMessage(new TextMessage("CONNECTED\nversion:1.2\nheart-beat:10000,10000\n\n\0"));
            }
        }

        @Override
        public synchronized void afterConnectionClosed(WebSocketSession session, CloseStatus status) {
            if (sessions.contains(session)) closures.add(session.getId());
        }
    }
}
