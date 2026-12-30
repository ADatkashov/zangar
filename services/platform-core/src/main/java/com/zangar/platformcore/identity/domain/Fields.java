package com.zangar.platformcore.identity.domain;

import java.time.Instant;
import java.time.format.DateTimeParseException;
import java.time.temporal.ChronoUnit;
import java.util.Set;
import tools.jackson.databind.JsonNode;

/** Strict reading of payload fields. A refusal never carries a value. */
public final class Fields {
    public static final Set<String> APPS = Set.of("client", "business", "pro", "control");
    public static final Set<String> AUDIENCES = Set.of("CLIENT", "PRO", "BUSINESS");

    private Fields() { }

    /** The payload breaks its contract. */
    public static final class Invalid extends RuntimeException {
        public Invalid() {
            super("invalid_payload", null, false, false);
        }
    }

    public static void require(boolean valid) {
        if (!valid) {
            throw new Invalid();
        }
    }

    public static String text(JsonNode payload, String field, int max) {
        String value = optionalText(payload, field, max);
        require(value != null && !value.isBlank());
        return value;
    }

    /** Null when absent. */
    public static String optionalText(JsonNode payload, String field, int max) {
        JsonNode node = payload.get(field);
        if (node == null || node.isNull()) {
            return null;
        }
        require(node.isString() && node.asString().length() <= max && node.asString().indexOf(0) < 0);
        return node.asString();
    }

    public static String oneOf(JsonNode payload, String field, Set<String> allowed) {
        String value = text(payload, field, 40);
        require(allowed.contains(value));
        return value;
    }

    public static boolean flag(JsonNode payload, String field) {
        JsonNode node = payload.get(field);
        require(node != null && node.isBoolean());
        return node.asBoolean();
    }

    public static int number(JsonNode payload, String field, int min, int max) {
        JsonNode node = payload.get(field);
        require(node != null && node.isIntegralNumber() && node.canConvertToInt()
                && node.asInt() >= min && node.asInt() <= max);
        return node.asInt();
    }

    public static Double coordinate(JsonNode payload, String field, double limit) {
        JsonNode node = payload.get(field);
        if (node == null || node.isNull()) {
            return null;
        }
        require(node.isNumber() && Math.abs(node.asDouble()) <= limit);
        return node.asDouble();
    }

    /** Null when absent. A time from the future would win every later conflict, so it is refused. */
    public static Instant optionalTime(JsonNode payload, String field, Instant sentAt) {
        String value = optionalText(payload, field, 40);
        if (value == null) {
            return null;
        }
        try {
            Instant time = Instant.parse(value).truncatedTo(ChronoUnit.MICROS);
            require(time.isAfter(Instant.EPOCH) && !time.isAfter(sentAt.plus(5, ChronoUnit.MINUTES)));
            return time;
        } catch (DateTimeParseException e) {
            throw new Invalid();
        }
    }

    public static Instant time(JsonNode payload, String field, Instant sentAt) {
        Instant time = optionalTime(payload, field, sentAt);
        require(time != null);
        return time;
    }
}
