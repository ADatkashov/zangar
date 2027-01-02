package com.zangar.homeservices.featureflags.application;

import java.util.List;

/**
 * Which operations need the Home Services direction to be switched on. Off means no new business: no public catalog,
 * no new or moved orders, no partner or specialist setup. Everything that serves an existing order stays open, so
 * does every removal, and Control is never gated.
 */
public final class DirectionGate {
    private static final String API = "/api/v1/";
    private static final List<String> CATALOG = List.of("services", "categories", "me/catalog", "me/home", "me/favorites", "me/favorite-masters");
    private static final List<String> SETUP = List.of("business-onboarding", "partner/services", "partner/specialists",
            "partner/schedule", "partner/profile", "partner/members", "partner/invitations", "partner/payment-settings",
            "pro/invite", "pro/availability", "me/order-drafts", "me/order-photos");

    private DirectionGate() {}

    /** {@code pattern} is the matched route template, for example {@code /api/v1/booking-requests/{id}}. */
    public static boolean requiresDirection(String method, String pattern) {
        if (pattern == null || !pattern.startsWith(API) || "DELETE".equals(method)) return false;
        String path = pattern.substring(API.length());
        if (under(path, CATALOG)) return true;
        if ("GET".equals(method) || "HEAD".equals(method)) return false;
        return under(path, SETUP) || newOrMovedOrder(path);
    }

    private static boolean newOrMovedOrder(String path) {
        return path.equals("booking-requests")
                || path.endsWith("booking-requests/{id}/reschedule") && !path.startsWith("control/");
    }

    private static boolean under(String path, List<String> prefixes) {
        return prefixes.stream().anyMatch(prefix -> path.equals(prefix) || path.startsWith(prefix + "/"));
    }
}
