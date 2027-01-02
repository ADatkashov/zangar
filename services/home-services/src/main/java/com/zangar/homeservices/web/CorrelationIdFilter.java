package com.zangar.homeservices.web;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.util.UUID;
import java.util.regex.Pattern;
import org.slf4j.MDC;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

/** Preserve legacy response IDs but only propagate random UUIDs into logs. */
@Component
@Order(Ordered.HIGHEST_PRECEDENCE)
public class CorrelationIdFilter extends OncePerRequestFilter {
    public static final String HEADER = "X-Correlation-Id";
    public static final String MDC_KEY = "correlationId";
    private static final Pattern SAFE = Pattern.compile("^[A-Za-z0-9._-]{8,64}$");

    private static final Pattern RANDOM_ID = Pattern.compile(
            "(?i)[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}");
    private static final ThreadLocal<String> RESPONSE_ID = new ThreadLocal<>();
    private static final org.slf4j.Logger EVENTS = org.slf4j.LoggerFactory.getLogger("zangar.http");

    public static String current() {
        return RESPONSE_ID.get();
    }

    @Override
    protected void doFilterInternal(HttpServletRequest req, HttpServletResponse res, FilterChain chain)
            throws ServletException, IOException {
        String id = req.getHeader(HEADER);
        if (id == null || !SAFE.matcher(id).matches()) {
            id = UUID.randomUUID().toString();
        }
        long start = System.nanoTime();
        boolean completed = false;
        try {
            RESPONSE_ID.set(id);
            MDC.put(MDC_KEY, RANDOM_ID.matcher(id).matches() ? id : UUID.randomUUID().toString());
            res.setHeader(HEADER, id);
            chain.doFilter(req, res);
            completed = true;
        } finally {
            RESPONSE_ID.remove();
            try {
                if (EVENTS.isDebugEnabled()) {
                    EVENTS.atDebug().addKeyValue("event_type", "http_dispatch")
                            .addKeyValue("duration_ms", (System.nanoTime() - start) / 1_000_000)
                            .addKeyValue("error_code", completed ? Integer.toString(res.getStatus()) : "exception")
                            .log("http_dispatch");
                }
            } finally {
                MDC.remove(MDC_KEY);
            }
        }
    }
}
