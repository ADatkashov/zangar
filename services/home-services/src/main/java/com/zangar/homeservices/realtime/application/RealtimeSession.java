package com.zangar.homeservices.realtime.application;

import com.zangar.homeservices.realtime.domain.Viewer;
import java.time.Instant;
import org.springframework.security.core.Authentication;

/** One open socket. Mutable only through {@link RealtimeSessions}. */
public final class RealtimeSession {
    private final String id;
    private final Instant openedAt;
    private final Runnable close;
    private volatile Authentication authentication;
    private volatile Instant expiresAt;
    private volatile boolean subscribed;
    private volatile Viewer viewer;
    private volatile Instant viewerAt;

    RealtimeSession(String id, Instant openedAt, Runnable close) {
        this.id = id;
        this.openedAt = openedAt;
        this.close = close;
    }

    public String id() { return id; }
    Instant openedAt() { return openedAt; }
    void close() { close.run(); }
    public Authentication authentication() { return authentication; }
    Instant expiresAt() { return expiresAt; }
    boolean subscribed() { return subscribed; }
    Viewer viewer() { return viewer; }
    Instant viewerAt() { return viewerAt; }

    void authenticate(Authentication auth, Instant expires, Viewer resolved, Instant now) {
        authentication = auth;
        expiresAt = expires;
        view(resolved, now);
    }

    void view(Viewer resolved, Instant now) {
        viewer = resolved;
        viewerAt = now;
    }

    void markSubscribed() { subscribed = true; }
}
