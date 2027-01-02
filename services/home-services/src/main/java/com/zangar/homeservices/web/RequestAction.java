package com.zangar.homeservices.web;

import jakarta.servlet.http.HttpServletRequest;
import org.springframework.web.servlet.HandlerMapping;

/** "METHOD route" of a request without its identifiers: the matched pattern, else the first three path segments. */
public final class RequestAction {
    private RequestAction() {}

    public static String of(HttpServletRequest req) {
        Object pattern = req.getAttribute(HandlerMapping.BEST_MATCHING_PATTERN_ATTRIBUTE);
        String route = pattern == null ? prefix(req.getRequestURI()) : pattern.toString();
        String action = req.getMethod() + " " + route;
        return action.length() > 160 ? action.substring(0, 160) : action;
    }

    private static String prefix(String uri) {
        String[] parts = uri.split("/", 5);
        return String.join("/", java.util.Arrays.copyOf(parts, Math.min(parts.length, 4)));
    }
}
