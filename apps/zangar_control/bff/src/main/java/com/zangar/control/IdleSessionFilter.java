package com.zangar.control;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.time.Clock;
import java.time.Duration;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

/**
 * Keeps the idle timeout meaning "the operator stopped working". The container counts every request, including the
 * reloads realtime starts by itself, so those are marked and judged against the last request a person caused. The mark
 * only ever shortens a session: a request without it behaves as before.
 */
@Profile("!setup")
@Component
class IdleSessionFilter extends OncePerRequestFilter {
    static final String BACKGROUND = "X-Zangar-Background";
    static final String LAST_ACTIVITY = IdleSessionFilter.class.getName() + ".lastActivity";

    private final Duration timeout;
    private final Clock clock;

    @Autowired
    IdleSessionFilter(@Value("${server.servlet.session.timeout}") Duration timeout) {
        this(timeout, Clock.systemUTC());
    }

    IdleSessionFilter(Duration timeout, Clock clock) {
        this.timeout = timeout;
        this.clock = clock;
    }

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain chain)
            throws ServletException, IOException {
        var session = request.getSession(false);
        if (session != null) {
            // A socket reconnect is nobody's action either; browsers cannot set headers on it.
            boolean background = request.getHeader(BACKGROUND) != null || "/ws".equals(request.getRequestURI());
            long now = clock.millis();
            if (!(session.getAttribute(LAST_ACTIVITY) instanceof Long last) || !background) {
                session.setAttribute(LAST_ACTIVITY, now);
            } else if (now - last >= timeout.toMillis()) {
                session.invalidate();
                response.setStatus(HttpServletResponse.SC_UNAUTHORIZED);
                return;
            }
        }
        chain.doFilter(request, response);
    }
}
