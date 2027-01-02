package com.zangar.homeservices.web;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.util.LinkedHashMap;
import java.util.Map;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;
import tools.jackson.databind.ObjectMapper;

/**
 * Minimal fixed-window rate limit for the anonymous (guest) read endpoints: 180 requests per minute per
 * client address across the public GET surface. Behind a reverse proxy the socket address is the proxy's, so the address
 * is the one the outermost trusted proxy saw in X-Forwarded-For (zangar.rate-limit.trusted-proxy-hops). Authenticated traffic is not counted. This bounds scraping and
 * abuse of the public Nominatim-backed geo search; the provider itself additionally serializes and caches
 * upstream calls (see NominatimGeoProvider).
 */
@Component
class PublicReadRateLimitFilter extends OncePerRequestFilter {
    static final int LIMIT_PER_MINUTE = 180;

    private final ObjectMapper mapper;
    private final Map<String, long[]> windows = new LinkedHashMap<>(256, 0.75f, true);

    private final int proxyHops;

    PublicReadRateLimitFilter(ObjectMapper mapper, @Value("${zangar.rate-limit.trusted-proxy-hops:1}") int proxyHops) {
        this.mapper = mapper;
        this.proxyHops = proxyHops;
    }

    /** Entries further left in X-Forwarded-For are sent by the caller and must not be trusted. */
    String clientAddress(HttpServletRequest req) {
        String forwarded = req.getHeader("X-Forwarded-For");
        if (proxyHops > 0 && forwarded != null) {
            String[] hops = forwarded.split(",");
            if (hops.length > 0) return hops[Math.max(0, hops.length - proxyHops)].strip();
        }
        return req.getRemoteAddr();
    }

    static boolean isPublicRead(HttpServletRequest req) {
        if (!"GET".equals(req.getMethod())) return false;
        String p = req.getRequestURI();
        return p.equals("/api/v1/me/home") || p.startsWith("/api/v1/me/home/") || p.startsWith("/api/v1/me/catalog/") || p.startsWith("/api/v1/me/geo/")
                || p.equals("/api/v1/services") || p.startsWith("/api/v1/services/") || p.equals("/api/v1/categories") || p.equals("/api/v1/verticals")
                || p.startsWith("/api/v1/links/") || p.startsWith("/l/") || p.startsWith("/.well-known/");
    }

    @Override
    protected void doFilterInternal(HttpServletRequest req, HttpServletResponse res, FilterChain chain)
            throws ServletException, IOException {
        if (isPublicRead(req) && req.getHeader("Authorization") == null) {
            String key = clientAddress(req);
            long minute = System.currentTimeMillis() / 60_000L;
            boolean limited;
            synchronized (windows) {
                long[] w = windows.get(key);
                if (w == null || w[0] != minute) {
                    w = new long[]{minute, 0};
                    windows.put(key, w);
                    if (windows.size() > 4096) {
                        java.util.Iterator<String> it = windows.keySet().iterator();
                        it.next();
                        it.remove();
                    }
                }
                limited = ++w[1] > LIMIT_PER_MINUTE;
            }
            if (limited) {
                res.setStatus(429);
                res.setContentType(MediaType.APPLICATION_JSON_VALUE);
                mapper.writeValue(res.getOutputStream(), ApiError.of("rate_limited", "Too many requests, try again later"));
                return;
            }
        }
        chain.doFilter(req, res);
    }
}
