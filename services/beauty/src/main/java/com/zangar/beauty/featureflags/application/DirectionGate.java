package com.zangar.beauty.featureflags.application;

/**
 * Which operations need the Beauty direction to be switched on. Off means no new business: no discovery, no new
 * or moved bookings, no salon or specialist setup. Whatever serves an existing booking stays open.
 */
public final class DirectionGate {
    private static final String API = "/api/v1/";

    private DirectionGate() {}

    /** {@code pattern} is the matched route template, for example {@code /api/v1/consumer/appointments/{id}}. */
    public static boolean requiresDirection(String method, String pattern) {
        if (pattern == null || !pattern.startsWith(API)) return false;
        String path = pattern.substring(API.length());
        boolean read = "GET".equals(method) || "HEAD".equals(method);
        if (path.equals("public/status")) return false;
        if (path.startsWith("public/") || path.startsWith("catalog/")) return true;
        if (path.startsWith("consumer/")) return consumer(method, path);
        if (path.startsWith("pro/")) return !read && !path.startsWith("pro/appointments/") && !path.startsWith("pro/notifications/");
        if (path.startsWith("partner/")) return partner(read, path);
        return false;
    }

    private static boolean consumer(String method, String path) {
        if (path.endsWith("/reschedule") || path.endsWith("/reschedule-slots")) return true;
        if (path.equals("consumer/appointments")) return "POST".equals(method);
        return path.startsWith("consumer/favorites/") && !"DELETE".equals(method);
    }

    private static boolean partner(boolean read, String path) {
        if (path.endsWith("/reschedule") || path.endsWith("/reschedule-slots")) return true;
        return !read && !path.startsWith("partner/appointments/") && !path.startsWith("partner/notifications/");
    }
}
