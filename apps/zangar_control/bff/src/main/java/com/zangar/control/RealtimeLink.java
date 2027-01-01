package com.zangar.control;

import jakarta.servlet.http.HttpSession;
import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.WebSocket;
import java.time.Duration;
import java.time.Instant;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.CompletionStage;
import java.util.function.Consumer;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.security.core.Authentication;
import org.springframework.web.socket.CloseStatus;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketSession;

/** One browser socket and its upstream socket. They live and die together. */
final class RealtimeLink implements WebSocket.Listener {
    private static final Logger log = LoggerFactory.getLogger(RealtimeLink.class);
    private static final Duration UPSTREAM_CONNECT = Duration.ofSeconds(10);
    /** Signals are a few hundred bytes. */
    static final int MAX_UPSTREAM_CHARS = 64 * 1024;
    private static final int MAX_PENDING_SENDS = 16;

    private final WebSocketSession browser;
    final HttpSession session;
    private final Authentication operator;
    private final RealtimeTokens tokens;
    private final Instant openedAt = Instant.now();
    private final Consumer<RealtimeLink> onClose;
    private final StringBuilder incoming = new StringBuilder();
    private CompletableFuture<WebSocket> upstream;
    private CompletableFuture<?> sends;
    private String sentToken;
    private int pending;
    private boolean ready;
    private boolean closed;

    RealtimeLink(WebSocketSession browser, HttpSession session, Authentication operator, RealtimeTokens tokens,
                 Consumer<RealtimeLink> onClose) {
        this.browser = browser;
        this.session = session;
        this.operator = operator;
        this.tokens = tokens;
        this.onClose = onClose;
    }

    void fromBrowser(String message, HttpClient client, URI url) {
        try {
            for (RealtimeFrames.Frame frame : RealtimeFrames.parse(message)) accept(frame, client, url);
        } catch (IllegalArgumentException refused) {
            close(CloseStatus.POLICY_VIOLATION);
        }
    }

    private synchronized void accept(RealtimeFrames.Frame frame, HttpClient client, URI url) {
        if (closed) return;
        switch (frame.kind()) {
            case CONNECT -> {
                String token = tokens.current(session, operator);
                if (upstream != null || token == null) throw new IllegalArgumentException("refused");
                sentToken = token;
                String connect = RealtimeFrames.connect(frame, token);
                upstream = client.newWebSocketBuilder().connectTimeout(UPSTREAM_CONNECT).buildAsync(url, this);
                sends = upstream.thenCompose(socket -> socket.sendText(connect, true));
                sends.whenComplete((done, failure) -> {
                    if (failure != null) failed("connect", failure);
                });
                ready = true;
            }
            case HEARTBEAT -> {
                if (ready) send(frame.text());
            }
            case OTHER -> {
                if (!ready) throw new IllegalArgumentException("not connected");
                send(frame.text());
            }
        }
    }

    /** Called periodically: ends a link whose session lost its access and hands a renewed token upstream. */
    void sweep(Duration signInTimeout) {
        synchronized (this) {
            if (closed) return;
            if (!ready) {
                if (Instant.now().isAfter(openedAt.plus(signInTimeout))) close(CloseStatus.POLICY_VIOLATION);
                return;
            }
        }
        String token = tokens.current(session, operator);
        if (token == null) {
            close(CloseStatus.POLICY_VIOLATION);
            return;
        }
        synchronized (this) {
            if (closed || token.equals(sentToken)) return;
            sentToken = token;
            send(RealtimeFrames.refresh(token));
        }
    }

    /** The JDK socket takes one send at a time; a peer that stops reading ends the link. */
    private synchronized void send(String frame) {
        if (++pending > MAX_PENDING_SENDS) {
            close(CloseStatus.SERVICE_OVERLOAD);
            return;
        }
        sends = sends.thenCompose(previous -> upstream.join().sendText(frame, true));
        sends.whenComplete((done, failure) -> {
            synchronized (this) {
                pending--;
            }
            if (failure != null) failed("send", failure);
        });
    }

    @Override
    public void onOpen(WebSocket socket) {
        synchronized (this) {
            if (closed) {
                socket.abort();
                return;
            }
        }
        socket.request(1);
    }

    @Override
    public CompletionStage<?> onText(WebSocket socket, CharSequence data, boolean last) {
        if (incoming.length() + data.length() > MAX_UPSTREAM_CHARS) {
            close(CloseStatus.TOO_BIG_TO_PROCESS);
            return null;
        }
        incoming.append(data);
        if (last) {
            String message = incoming.toString();
            incoming.setLength(0);
            try {
                browser.sendMessage(new TextMessage(message));
            } catch (IOException | RuntimeException failure) {
                failed("deliver", failure);
                return null;
            }
        }
        socket.request(1);
        return null;
    }

    @Override
    public CompletionStage<?> onClose(WebSocket socket, int statusCode, String reason) {
        close(CloseStatus.NORMAL);
        return null;
    }

    @Override
    public void onError(WebSocket socket, Throwable error) {
        failed("upstream", error);
    }

    /** The type only: a message could quote a frame, and a frame carries the token. */
    private void failed(String stage, Throwable failure) {
        log.warn("realtime relay {} failed: {}", stage, failure.getClass().getSimpleName());
        close(CloseStatus.SERVER_ERROR);
    }

    void close(CloseStatus status) {
        CompletableFuture<WebSocket> open;
        synchronized (this) {
            if (closed) return;
            closed = true;
            open = upstream;
        }
        // Free the session's slot first: whoever sees either socket close may open the next one at once.
        onClose.accept(this);
        if (open != null) {
            open.thenAccept(socket -> socket.sendClose(WebSocket.NORMAL_CLOSURE, "")
                    .orTimeout(5, java.util.concurrent.TimeUnit.SECONDS)
                    .whenComplete((done, failure) -> socket.abort()));
        }
        try {
            browser.close(status);
        } catch (IOException | RuntimeException gone) {
            log.debug("realtime relay browser socket was already gone");
        }
    }
}
