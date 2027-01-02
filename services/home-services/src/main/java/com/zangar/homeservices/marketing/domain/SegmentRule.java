package com.zangar.homeservices.marketing.domain;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.regex.Pattern;
import tools.jackson.databind.JsonNode;

/**
 * Whitelist DSL for audiences: {"all":[{"field":"orders_completed","op":"gte","value":1}, ...]}.
 * Fields, operators and value ranges are fixed here; the produced SQL contains only literals from this class and
 * named parameters, so a rule can never inject SQL or reach other tables.
 */
public final class SegmentRule {
    static final int MAX_CONDITIONS = 8;
    private static final Pattern SLUG = Pattern.compile("^[a-z][a-z0-9-]{1,40}$");
    private static final Pattern DIRECTION = Pattern.compile("^[a-z][a-z_]{1,39}$");
    private static final Pattern STATUS = Pattern.compile("^(active|inactive|restricted)$");
    private static final Pattern ROLE = Pattern.compile("^(OWNER|MANAGER|STAFF|VIEWER)$");
    private static final Map<String, String> OPS = Map.of("eq", "=", "gte", ">=", "lte", "<=");

    /** Compiled predicate (SQL over alias {@code u}) and its named parameters. */
    public record Compiled(String where, Map<String, Object> params) {}

    private SegmentRule() {}

    /** @throws IllegalArgumentException with a customer-safe reason when the rule is not valid */
    public static Compiled compile(JsonNode rule) {
        return compile(Audience.CLIENT, rule);
    }

    /**
     * Fields by audience. All: orders_completed, days_since_last_order, city, direction. PRO also status; BUSINESS also role
     * (the member's) and active_offers (of the company). A specialist's and a company's orders are the jobs they completed.
     */
    public static Compiled compile(Audience audience, JsonNode rule) {
        if (rule == null || !rule.isObject() || rule.size() != 1 || !rule.has("all") || !rule.get("all").isArray()) {
            throw new IllegalArgumentException("Rule must be {\"all\": [conditions]}");
        }
        JsonNode all = rule.get("all");
        if (all.size() > MAX_CONDITIONS) throw new IllegalArgumentException("At most " + MAX_CONDITIONS + " conditions");
        List<String> parts = new ArrayList<>();
        Map<String, Object> params = new HashMap<>();
        int i = 0;
        for (JsonNode c : all) {
            if (!c.isObject() || c.size() != 3 || !c.has("field") || !c.has("op") || !c.has("value")) {
                throw new IllegalArgumentException("Each condition needs exactly field, op and value");
            }
            String field = c.get("field").asText("");
            String op = c.get("op").asText("");
            JsonNode value = c.get("value");
            String p = "p" + i++;
            switch (field) {
                case "orders_completed" -> {
                    parts.add("u.orders_completed " + sqlOp(op) + " :" + p);
                    params.put(p, intValue(value, 0, 10_000));
                }
                case "days_since_last_order" -> {
                    if (op.equals("eq")) throw new IllegalArgumentException("days_since_last_order supports gte and lte");
                    parts.add("u.days_since_last_order " + sqlOp(op) + " :" + p);
                    params.put(p, intValue(value, 0, 3650));
                }
                case "city" -> addList(parts, params, p, "city", op, value, SLUG);
                case "direction" -> addList(parts, params, p, "direction", op, value, DIRECTION);
                case "status" -> {
                    only(audience == Audience.PRO, field);
                    addList(parts, params, p, "status", op, value, STATUS);
                }
                case "role" -> {
                    only(audience == Audience.BUSINESS, field);
                    addList(parts, params, p, "role", op, value, ROLE);
                }
                case "active_offers" -> {
                    only(audience == Audience.BUSINESS, field);
                    parts.add("u.active_offers " + sqlOp(op) + " :" + p);
                    params.put(p, intValue(value, 0, 10_000));
                }
                default -> throw new IllegalArgumentException("Unknown field: " + field);
            }
        }
        return new Compiled(parts.isEmpty() ? "TRUE" : String.join(" AND ", parts), params);
    }

    private static void only(boolean allowed, String field) {
        if (!allowed) throw new IllegalArgumentException("Unknown field: " + field);
    }

    private static void addList(List<String> parts, Map<String, Object> params, String p, String column, String op, JsonNode value,
                                Pattern allowed) {
        if (!op.equals("in") || !value.isArray() || value.isEmpty() || value.size() > 20) {
            throw new IllegalArgumentException(column + " supports op in with 1..20 values");
        }
        List<String> values = new ArrayList<>();
        for (JsonNode v : value) {
            String s = v.asText("");
            if (!allowed.matcher(s).matches()) throw new IllegalArgumentException("Invalid " + column + " value");
            values.add(s);
        }
        parts.add("u." + column + " IN (:" + p + ")");
        params.put(p, values);
    }

    private static String sqlOp(String op) {
        String sql = OPS.get(op);
        if (sql == null) throw new IllegalArgumentException("Unknown operator: " + op);
        return sql;
    }

    private static int intValue(JsonNode v, int min, int max) {
        if (!v.isIntegralNumber() || v.asLong() < min || v.asLong() > max) {
            throw new IllegalArgumentException("Value must be an integer between " + min + " and " + max);
        }
        return v.asInt();
    }
}
