package com.zangar.homeservices.marketing.domain;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import tools.jackson.databind.JsonNode;

/**
 * Whitelist conditions of a scenario, in the shape of {@link SegmentRule}. Consumers use the segment fields; businesses and
 * specialists have their own numeric fields. The produced SQL holds only literals from here and named parameters.
 */
public final class AutomationConditions {
    private static final Map<String, String> OPS = Map.of("eq", "=", "gte", ">=", "lte", "<=");
    private static final Set<String> PARTNER_FIELDS = Set.of("active_services", "active_specialists", "completed_orders");
    private static final Set<String> SPECIALIST_FIELDS = Set.of("partner_active_services", "partner_completed_orders");

    private AutomationConditions() {}

    /** @throws IllegalArgumentException with an operator-safe reason when the rule is not valid */
    public static SegmentRule.Compiled compile(AutomationTrigger.SubjectType subject, JsonNode rule) {
        var audience = subject.audience();
        if (audience.isPresent()) return SegmentRule.compile(audience.get(), rule);
        Set<String> fields = subject == AutomationTrigger.SubjectType.PARTNER ? PARTNER_FIELDS : SPECIALIST_FIELDS;
        if (rule == null || !rule.isObject() || rule.size() != 1 || !rule.has("all") || !rule.get("all").isArray()) {
            throw new IllegalArgumentException("Rule must be {\"all\": [conditions]}");
        }
        if (rule.get("all").size() > SegmentRule.MAX_CONDITIONS) {
            throw new IllegalArgumentException("At most " + SegmentRule.MAX_CONDITIONS + " conditions");
        }
        List<String> parts = new ArrayList<>();
        Map<String, Object> params = new HashMap<>();
        for (JsonNode c : rule.get("all")) {
            if (!c.isObject() || c.size() != 3 || !c.has("field") || !c.has("op") || !c.has("value")) {
                throw new IllegalArgumentException("Each condition needs exactly field, op and value");
            }
            String field = c.get("field").asText("");
            String op = OPS.get(c.get("op").asText(""));
            JsonNode value = c.get("value");
            if (!fields.contains(field)) throw new IllegalArgumentException("Unknown field: " + field);
            if (op == null) throw new IllegalArgumentException("Unknown operator");
            if (!value.isIntegralNumber() || value.asLong() < 0 || value.asLong() > 100_000) {
                throw new IllegalArgumentException("Value must be an integer between 0 and 100000");
            }
            String p = "p" + params.size();
            parts.add("u." + field + " " + op + " :" + p);
            params.put(p, value.asInt());
        }
        return new SegmentRule.Compiled(parts.isEmpty() ? "TRUE" : String.join(" AND ", parts), params);
    }
}
