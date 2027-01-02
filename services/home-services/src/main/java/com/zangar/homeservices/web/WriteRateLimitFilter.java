package com.zangar.homeservices.web;

import com.zangar.homeservices.shared.SecurityEvents;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.Map;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;
import tools.jackson.databind.ObjectMapper;

/**
 * Fixed-window rate limit for authenticated write traffic: a per-caller budget plus a coarse
 * global ceiling, both per minute. This filter runs after the security chain, so the bucket key is
 * the verified subject: rotating tokens does not buy a new budget, and an unverified claim never
 * selects a bucket (nobody can burn a victim's). Without an authenticated principal the key is a
 * hash of the bearer token. Only requests within the per-caller budget count against the global
 * ceiling, so one caller's rejected requests cannot block others. Defaults (300/min per caller,
 * 5000/min global) are far above human UI rates and fixture bursts, and bound automated spam
 * (order/review/dispute creation loops, credential-stuffing retries). Anonymous writes (deep link
 * counting) have their own budget per address and their own, lower ceiling (1000/min), and never
 * count towards the authenticated ceiling, so they cannot block a signed-in caller. Set a limit to 0 to
 * disable that dimension. PSP webhooks are exempt: they are signature-authenticated provider
 * callbacks whose retries are legitimate bursts. Reads keep their existing limits
 * ({@link PublicReadRateLimitFilter}); identity-side OTP limits live in Keycloak.
 */
@Component
class WriteRateLimitFilter extends OncePerRequestFilter {
    static final int DEFAULT_PER_TOKEN_PER_MINUTE = 300;
    static final int DEFAULT_GLOBAL_PER_MINUTE = 5000;
    static final int DEFAULT_ANONYMOUS_PER_MINUTE = 1000;

    private final ObjectMapper mapper;
    private final SecurityEvents events;
    private final int perTokenLimit;
    private final int globalLimit;
    private final int anonymousLimit;
    private final Window signedIn = new Window();
    private final Window anonymous = new Window();

    /** Per-caller and overall counts of the current minute; guarded by the instance. */
    private static final class Window {
        private final Map<String, long[]> callers = new LinkedHashMap<>(256, 0.75f, true);
        private long[] total = {0, 0};

        synchronized boolean limited(String key, long minute, int perCallerLimit, int totalLimit) {
            if (total[0] != minute) total = new long[]{minute, 0};
            boolean limited = false;
            if (key != null && perCallerLimit > 0) {
                long[] w = callers.get(key);
                if (w == null || w[0] != minute) {
                    w = new long[]{minute, 0};
                    callers.put(key, w);
                    if (callers.size() > 8192) {
                        java.util.Iterator<String> it = callers.keySet().iterator();
                        it.next();
                        it.remove();
                    }
                }
                limited = ++w[1] > perCallerLimit;
            }
            return limited || totalLimit > 0 && ++total[1] > totalLimit;
        }
    }

    WriteRateLimitFilter(ObjectMapper mapper, SecurityEvents events,
                         @Value("${zangar.security.write-rate-limit-per-minute:" + DEFAULT_PER_TOKEN_PER_MINUTE + "}") int perTokenLimit,
                         @Value("${zangar.security.write-rate-limit-global-per-minute:" + DEFAULT_GLOBAL_PER_MINUTE + "}") int globalLimit,
                         @Value("${zangar.security.write-rate-limit-anonymous-per-minute:" + DEFAULT_ANONYMOUS_PER_MINUTE + "}")
                         int anonymousLimit) {
        this.anonymousLimit = anonymousLimit;
        this.mapper = mapper;
        this.events = events;
        this.perTokenLimit = perTokenLimit;
        this.globalLimit = globalLimit;
    }

    static boolean isCountedWrite(HttpServletRequest req) {
        String method = req.getMethod();
        if (!("POST".equals(method) || "PUT".equals(method) || "PATCH".equals(method) || "DELETE".equals(method))) {
            return false;
        }
        String p = req.getRequestURI();
        return p.startsWith("/api/v1/") && !p.startsWith("/api/v1/payments/webhooks/");
    }

    private static String callerKey(HttpServletRequest req) {
        java.security.Principal principal = req.getUserPrincipal();
        return principal != null && principal.getName() != null ? "sub:" + principal.getName()
                : tokenKey(req.getHeader("Authorization"));
    }

    private static String tokenKey(String authorization) {
        if (authorization == null || !authorization.startsWith("Bearer ")) return null;
        String token = authorization.substring("Bearer ".length()).trim();
        if (token.isEmpty()) return null;
        try {
            byte[] hash = MessageDigest.getInstance("SHA-256").digest(token.getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(hash).substring(0, 16);
        } catch (NoSuchAlgorithmException e) {
            return "unhashed-" + token.length(); // SHA-256 is guaranteed on every JVM; defensive only
        }
    }

    /** The one write that needs no sign-in: counting a deep link open. */
    private static boolean isAnonymousWrite(HttpServletRequest req) {
        return req.getUserPrincipal() == null && req.getHeader("Authorization") == null
                && req.getRequestURI().startsWith("/api/v1/links/");
    }

    @Override
    protected void doFilterInternal(HttpServletRequest req, HttpServletResponse res, FilterChain chain)
            throws ServletException, IOException {
        if (isCountedWrite(req)) {
            long minute = System.currentTimeMillis() / 60_000L;
            boolean limited = isAnonymousWrite(req)
                    ? anonymous.limited("ip:" + req.getRemoteAddr(), minute, perTokenLimit, anonymousLimit)
                    : signedIn.limited(callerKey(req), minute, perTokenLimit, globalLimit);
            if (limited) {
                if (req.getUserPrincipal() != null) {
                    events.record(new SecurityEvents.Event(SecurityEvents.Type.WRITE_RATE_LIMITED, null, RequestAction.of(req),
                            null, null, "rate_limited", null));
                }
                res.setStatus(429);
                res.setContentType(MediaType.APPLICATION_JSON_VALUE);
                res.setHeader("Retry-After", "60");
                mapper.writeValue(res.getOutputStream(), ApiError.of("rate_limited", "Too many requests, try again later"));
                return;
            }
        }
        chain.doFilter(req, res);
    }
}
