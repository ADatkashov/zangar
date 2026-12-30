package com.zangar.homeservices.web;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.util.LinkedHashMap;
import java.util.Map;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;
import tools.jackson.databind.ObjectMapper;

/**
 * Minimal fixed-window rate limit for the anonymous (guest) read endpoints: 180 requests per minute per
 * client IP across the public GET surface. Authenticated traffic is not counted. This bounds scraping and
 * abuse of the public Nominatim-backed geo search; the provider itself additionally serializes and caches
 * upstream calls (see NominatimGeoProvider).
 */
@Component
class PublicReadRateLimitFilter extends OncePerRequestFilter {
    static final int LIMIT_PER_MINUTE = 180;

    private final ObjectMapper mapper;
    private final Map<String, long[]> windows = new LinkedHashMap<>(256, 0.75f, true);

    PublicReadRateLimitFilter(ObjectMapper mapper) {
        this.mapper = mapper;
    }

    static boolean isPublicRead(HttpServletRequest req) {
        if (!"GET".equals(req.getMethod())) return false;
        String p = req.getRequestURI();
        return p.equals("/api/v1/me/home") || p.startsWith("/api/v1/me/home/") || p.startsWith("/api/v1/me/catalog/") || p.startsWith("/api/v1/me/geo/")
                || p.equals("/api/v1/services") || p.startsWith("/api/v1/services/") || p.equals("/api/v1/categories") || p.equals("/api/v1/verticals")
                || p.startsWith("/api/v1/links/");
    }

    @Override
    protected void doFilterInternal(HttpServletRequest req, HttpServletResponse res, FilterChain chain)
            throws ServletException, IOException {
        if (isPublicRead(req) && req.getHeader("Authorization") == null) {
            String key = req.getRemoteAddr();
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
