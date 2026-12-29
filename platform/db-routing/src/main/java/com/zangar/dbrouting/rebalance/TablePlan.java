package com.zangar.dbrouting.rebalance;

import java.util.List;
import java.util.regex.Pattern;

/**
 * Declares, per domain, which tables hold a city's data, in insert (parent-first) order. The predicate
 * selects the city's rows and contains exactly one {@code ?} for the city id.
 */
public record TablePlan(String domain, List<Table> tables) {
    public record Table(String name, String cityPredicate) {
        private static final Pattern IDENTIFIER = Pattern.compile("[a-z_][a-z0-9_]*");

        public Table {
            if (!IDENTIFIER.matcher(name).matches()) {
                throw new IllegalArgumentException("not a plain table name: " + name);
            }
            if (cityPredicate.chars().filter(c -> c == '?').count() != 1) {
                throw new IllegalArgumentException("predicate needs exactly one ? for the city id: " + name);
            }
        }
    }

    public TablePlan {
        tables = List.copyOf(tables);
    }
}
