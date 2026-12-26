package com.zangar.homeservices.web;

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
 * Fixed-window rate limit for authenticated write traffic: a per-token budget plus a coarse
 * global ceiling, both per minute. The bucket key is a hash of the bearer token, never a claim
 * parsed without verification — a forged token gets its own bucket and cannot burn a victim's
 * budget, and rotating tokens still hits the global ceiling. Defaults (300/min per token,
 * 5000/min global) are far above human UI rates and fixture bursts, and bound automated spam
 * (order/review/dispute creation loops, credential-stuffing retries). Set a limit to 0 to
 * disable that dimension. PSP webhooks are exempt: they are signature-authenticated provider
 * callbacks whose retries are legitimate bursts. Reads keep their existing limits
 * ({@link PublicReadRateLimitFilter}); identity-side OTP limits live in Keycloak.
 */
@Component
class WriteRateLimitFilter extends OncePerRequestFilter {
    static final int DEFAULT_PER_TOKEN_PER_MINUTE = 300;
    static final int DEFAULT_GLOBAL_PER_MINUTE = 5000;

    private final ObjectMapper mapper;
    private final int perTokenLimit;
    private final int globalLimit;
    private final Map<String, long[]> windows = new LinkedHashMap<>(256, 0.75f, true);
    private long[] globalWindow = {0, 0};

    WriteRateLimitFilter(ObjectMapper mapper,
                         @Value("${zangar.security.write-rate-limit-per-minute:" + DEFAULT_PER_TOKEN_PER_MINUTE + "}") int perTokenLimit,
                         @Value("${zangar.security.write-rate-limit-global-per-minute:" + DEFAULT_GLOBAL_PER_MINUTE + "}") int globalLimit) {
        this.mapper = mapper;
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

    @Override
    protected void doFilterInternal(HttpServletRequest req, HttpServletResponse res, FilterChain chain)
            throws ServletException, IOException {
        if (isCountedWrite(req) && (perTokenLimit > 0 || globalLimit > 0)) {
            String key = tokenKey(req.getHeader("Authorization"));
            long minute = System.currentTimeMillis() / 60_000L;
            boolean limited;
            synchronized (windows) {
                if (globalWindow[0] != minute) globalWindow = new long[]{minute, 0};
                limited = globalLimit > 0 && ++globalWindow[1] > globalLimit;
                if (!limited && key != null && perTokenLimit > 0) {
                    long[] w = windows.get(key);
                    if (w == null || w[0] != minute) {
                        w = new long[]{minute, 0};
                        windows.put(key, w);
                        if (windows.size() > 8192) {
                            java.util.Iterator<String> it = windows.keySet().iterator();
                            it.next();
                            it.remove();
                        }
                    }
                    limited = ++w[1] > perTokenLimit;
                }
            }
            if (limited) {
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
