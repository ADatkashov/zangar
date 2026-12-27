package com.zangar.control;

import jakarta.servlet.http.HttpSession;
import jakarta.servlet.http.HttpSessionBindingEvent;
import jakarta.servlet.http.HttpSessionBindingListener;
import java.net.URI;
import java.net.http.HttpClient;
import java.time.Duration;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.Executors;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.TimeUnit;
import org.slf4j.LoggerFactory;
import org.springframework.security.core.Authentication;
import org.springframework.web.socket.BinaryMessage;
import org.springframework.web.socket.CloseStatus;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketSession;
import org.springframework.web.socket.handler.AbstractWebSocketHandler;
import org.springframework.web.socket.handler.ConcurrentWebSocketSessionDecorator;
import org.springframework.web.util.WebUtils;

/** The browser's {@code /ws}: Control Web holds no token, so the BFF relays the socket and signs in for it. */
final class RealtimeRelay extends AbstractWebSocketHandler implements AutoCloseable {
    static final String SESSION = "control.realtime.session";
    static final String OPERATOR = "control.realtime.operator";
    /** Tabs of one operator; stays below the backend's limit of 8 per person. */
    static final int MAX_PER_SESSION = 4;
    static final int MAX_TOTAL = 200;
    private static final int MAX_BROWSER_BYTES = 8 * 1024;

    private final URI upstream;
    private final RealtimeTokens tokens;
    private final Duration signInTimeout;
    private final HttpClient client = HttpClient.newBuilder().followRedirects(HttpClient.Redirect.NEVER).build();
    private final Map<String, RealtimeLink> links = new ConcurrentHashMap<>();
    private final ScheduledExecutorService sweeper = Executors.newSingleThreadScheduledExecutor(task -> {
        Thread thread = new Thread(task, "realtime-relay");
        thread.setDaemon(true);
        return thread;
    });

    RealtimeRelay(URI upstream, RealtimeTokens tokens, Duration sweepEvery, Duration signInTimeout) {
        this.upstream = upstream;
        this.tokens = tokens;
        this.signInTimeout = signInTimeout;
        sweeper.scheduleWithFixedDelay(this::sweep, sweepEvery.toMillis(), sweepEvery.toMillis(), TimeUnit.MILLISECONDS);
    }

    @Override
    public void afterConnectionEstablished(WebSocketSession browser) throws Exception {
        browser.setTextMessageSizeLimit(MAX_BROWSER_BYTES);
        HttpSession session = (HttpSession) browser.getAttributes().get(SESSION);
        Authentication operator = (Authentication) browser.getAttributes().get(OPERATOR);
        var link = new RealtimeLink(new ConcurrentWebSocketSessionDecorator(browser, 10_000, 256 * 1024), session,
                operator, tokens, closed -> links.remove(browser.getId(), closed));
        if (!register(browser.getId(), link)) browser.close(CloseStatus.SERVICE_OVERLOAD);
    }

    private synchronized boolean register(String id, RealtimeLink link) {
        try {
            if (links.size() >= MAX_TOTAL
                    || links.values().stream().filter(l -> l.session == link.session).count() >= MAX_PER_SESSION) return false;
            links.put(id, link);
            watch(link.session);
            return true;
        } catch (IllegalStateException loggedOut) {
            links.remove(id);
            return false;
        }
    }

    /** Logout and session expiry unbind the attribute, which ends every socket of that session. */
    private void watch(HttpSession session) {
        synchronized (WebUtils.getSessionMutex(session)) {
            if (session.getAttribute(Watch.NAME) == null) session.setAttribute(Watch.NAME, new Watch(this));
        }
    }

    private void endSession(HttpSession session) {
        links.values().stream().filter(l -> l.session == session).forEach(l -> l.close(CloseStatus.POLICY_VIOLATION));
    }

    private record Watch(RealtimeRelay relay) implements HttpSessionBindingListener {
        static final String NAME = "control.realtime.watch";

        @Override
        public void valueUnbound(HttpSessionBindingEvent event) {
            relay.endSession(event.getSession());
        }
    }

    @Override
    protected void handleTextMessage(WebSocketSession browser, TextMessage message) {
        RealtimeLink link = links.get(browser.getId());
        if (link != null) link.fromBrowser(message.getPayload(), client, upstream);
    }

    @Override
    protected void handleBinaryMessage(WebSocketSession browser, BinaryMessage message) {
        end(browser, CloseStatus.NOT_ACCEPTABLE);
    }

    @Override
    public void handleTransportError(WebSocketSession browser, Throwable error) {
        end(browser, CloseStatus.SERVER_ERROR);
    }

    @Override
    public void afterConnectionClosed(WebSocketSession browser, CloseStatus status) {
        end(browser, CloseStatus.NORMAL);
    }

    private void end(WebSocketSession browser, CloseStatus status) {
        RealtimeLink link = links.get(browser.getId());
        if (link != null) link.close(status);
    }

    private void sweep() {
        for (RealtimeLink link : links.values()) {
            try {
                link.sweep(signInTimeout);
            } catch (RuntimeException failure) {
                LoggerFactory.getLogger(RealtimeRelay.class)
                        .warn("realtime relay sweep failed: {}", failure.getClass().getSimpleName());
                link.close(CloseStatus.SERVER_ERROR);
            }
        }
    }

    @Override
    public void close() {
        sweeper.shutdownNow();
        links.values().forEach(l -> l.close(CloseStatus.GOING_AWAY));
        client.shutdownNow();
    }
}
