package com.zangar.homeservices.realtime.application;

import com.zangar.homeservices.realtime.domain.Viewer;
import com.zangar.homeservices.web.ApiException;
import io.micrometer.core.instrument.Gauge;
import io.micrometer.core.instrument.MeterRegistry;
import java.time.Clock;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;

/** Open sockets of this instance: limits, token lifetime and each session's current permissions. */
@Component
public class RealtimeSessions {
    private final Map<String, RealtimeSession> sessions = new ConcurrentHashMap<>();
    private final ViewerResolver viewers;
    private final RealtimeProperties properties;
    private final MeterRegistry meters;
    private final Clock clock;

    RealtimeSessions(ViewerResolver viewers, RealtimeProperties properties, MeterRegistry meters, Clock clock) {
        this.viewers = viewers;
        this.properties = properties;
        this.meters = meters;
        this.clock = clock;
        for (var app : com.zangar.homeservices.realtime.domain.ClientApp.values()) {
            Gauge.builder("zangar.realtime.sessions", this, s -> s.count(app)).tag("app", app.code()).register(meters);
        }
    }

    /**
     * A new socket; false when it must be closed at once because the instance is full. Sockets still waiting to sign in
     * share a small pool in which the newest wins: idle anonymous sockets are pushed out instead of locking others out.
     */
    public synchronized boolean open(String id, Runnable close) {
        List<RealtimeSession> waiting = sessions.values().stream().filter(s -> s.authentication() == null).toList();
        if (waiting.size() >= properties.maxUnauthenticatedSessions()) {
            waiting.stream().min(java.util.Comparator.comparing(RealtimeSession::openedAt))
                    .ifPresent(oldest -> drop(oldest, "unauthenticated_capacity"));
        }
        if (sessions.size() >= properties.maxSessions()) {
            reject("capacity");
            return false;
        }
        sessions.put(id, new RealtimeSession(id, clock.instant(), close));
        return true;
    }

    public void remove(String id) { sessions.remove(id); }

    public synchronized void authenticate(String id, Authentication auth) {
        RealtimeSession session = require(id);
        if (!(auth.getPrincipal() instanceof Jwt jwt) || session.authentication() != null) throw denied("protocol");
        Viewer viewer = viewers.resolve(auth);
        long open = sessions.values().stream().filter(s -> s.viewer() != null && s.viewer().subject().equals(jwt.getSubject())).count();
        if (open >= properties.maxSessionsPerSubject()) throw denied("too_many_sessions");
        session.authenticate(auth, jwt.getExpiresAt(), viewer, clock.instant());
        meters.counter("zangar.realtime.authenticated", "app", viewer.app().code()).increment();
    }

    /** A newer token for the same person in the same app extends the session; anything else is refused. */
    public void refresh(String id, Authentication auth) {
        RealtimeSession session = require(id);
        if (session.authentication() == null
                || !(session.authentication().getPrincipal() instanceof Jwt old) || !(auth.getPrincipal() instanceof Jwt next)
                || !old.getSubject().equals(next.getSubject())
                || !java.util.Objects.equals(old.getClaimAsString("azp"), next.getClaimAsString("azp"))) {
            throw denied("protocol");
        }
        session.authenticate(auth, next.getExpiresAt(), viewers.resolve(auth), clock.instant());
    }

    public void requireAuthenticated(String id) {
        if (require(id).authentication() == null) throw denied("unauthorized");
    }

    public void subscribed(String id) {
        Optional.ofNullable(sessions.get(id)).ifPresent(RealtimeSession::markSubscribed);
    }

    Collection<RealtimeSession> listening() {
        return sessions.values().stream().filter(RealtimeSession::subscribed).toList();
    }

    public boolean anyListening() {
        return sessions.values().stream().anyMatch(RealtimeSession::subscribed);
    }

    /** Permissions as they are now: a removed member or deactivated operator stops receiving within the TTL. */
    Optional<Viewer> currentViewer(RealtimeSession session) {
        Instant now = clock.instant();
        if (session.expiresAt() == null || !now.isBefore(session.expiresAt())) return Optional.empty();
        if (now.isAfter(session.viewerAt().plus(properties.viewerTtl()))) {
            try {
                session.view(viewers.resolve(session.authentication()), now);
            } catch (ApiException revoked) {
                drop(session, "revoked");
                return Optional.empty();
            }
        }
        return Optional.of(session.viewer());
    }

    /** Closes sockets whose token ran out or that never signed in. */
    public void sweep() {
        Instant now = clock.instant();
        List<RealtimeSession> overdue = sessions.values().stream().filter(s -> s.authentication() == null
                ? now.isAfter(s.openedAt().plus(properties.connectTimeout()))
                : s.expiresAt() != null && !now.isBefore(s.expiresAt())).toList();
        overdue.forEach(s -> drop(s, s.authentication() == null ? "connect_timeout" : "token_expired"));
    }

    private void drop(RealtimeSession session, String reason) {
        reject(reason);
        sessions.remove(session.id());
        session.close();
    }

    private long count(com.zangar.homeservices.realtime.domain.ClientApp app) {
        return sessions.values().stream().filter(s -> s.viewer() != null && s.viewer().app() == app).count();
    }

    private RealtimeSession require(String id) {
        RealtimeSession session = id == null ? null : sessions.get(id);
        if (session == null) throw denied("unauthorized");
        return session;
    }

    public void reject(String reason) {
        meters.counter("zangar.realtime.rejected", "reason", reason).increment();
    }

    private ApiException denied(String reason) {
        reject(reason);
        return new ApiException(HttpStatus.FORBIDDEN, reason, "Access denied");
    }
}
