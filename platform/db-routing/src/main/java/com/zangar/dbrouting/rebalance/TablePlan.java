package com.zangar.dbrouting.rebalance;

import com.zangar.dbrouting.RoutingException;
import java.sql.Connection;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;
import java.util.regex.Pattern;
import javax.sql.DataSource;

/**
 * Declares, per domain, what a city move copies. {@code tables} hold a city's rows: the predicate selects them and
 * contains exactly one {@code ?} for the city id. {@code reference} tables are copied to the other shard but belong to
 * no city. {@code softReferences} are references without a foreign key whose target must travel along.
 */
public record TablePlan(String domain, List<Table> tables, List<Reference> reference,
                        List<SoftReference> softReferences) {
    private static final Pattern IDENTIFIER = Pattern.compile("[a-z_][a-z0-9_]*");

    public record Table(String name, String cityPredicate) {
        public Table {
            identifier(name);
            if (cityPredicate.chars().filter(c -> c == '?').count() != 1) {
                throw new IllegalArgumentException("predicate needs exactly one ? for the city id: " + name);
            }
        }
    }

    /** An empty key means the primary key. */
    public record Reference(String name, List<String> key) {
        public Reference {
            identifier(name);
            key = key.stream().map(TablePlan::identifier).toList();
        }
    }

    public record SoftReference(String child, List<String> childColumns, String parent, List<String> parentColumns) {
        public SoftReference {
            identifier(child);
            identifier(parent);
            childColumns = childColumns.stream().map(TablePlan::identifier).toList();
            parentColumns = parentColumns.stream().map(TablePlan::identifier).toList();
            if (childColumns.size() != parentColumns.size()) {
                throw new IllegalArgumentException("reference columns do not pair up: " + child);
            }
        }
    }

    public TablePlan {
        tables = List.copyOf(tables);
        reference = List.copyOf(reference);
        softReferences = List.copyOf(softReferences);
    }

    public TablePlan(String domain, List<Table> tables) {
        this(domain, tables, List.of(), List.of());
    }

    private static String identifier(String name) {
        if (!IDENTIFIER.matcher(name).matches()) {
            throw new IllegalArgumentException("not a plain name: " + name);
        }
        return name;
    }

    /**
     * The plan the domain's own migrations declare ({@code city_move_catalog()}). Names only: every predicate is
     * built here from validated identifiers.
     */
    public static TablePlan load(DataSource shard, String domain) {
        try (Connection connection = shard.getConnection()) {
            List<Table> tables = new ArrayList<>();
            List<Reference> reference = new ArrayList<>();
            for (List<String> row : Sql.rows(connection, "SELECT table_name, placement, via_column, via_table, "
                    + "key_columns FROM city_move_catalog()")) {
                switch (row.get(1)) {
                    case "city" -> tables.add(new Table(row.get(0), predicate(row.get(2), row.get(3))));
                    case "reference" -> reference.add(new Reference(row.get(0), array(row.get(4))));
                    default -> { }
                }
            }
            List<SoftReference> soft = Sql.rows(connection, "SELECT child, child_columns, parent, parent_columns "
                    + "FROM city_move_soft_references()").stream()
                    .map(r -> new SoftReference(r.get(0), array(r.get(1)), r.get(2), array(r.get(3)))).toList();
            return new TablePlan(domain, tables, reference, soft);
        } catch (SQLException e) {
            throw new RoutingException("cannot read the city move catalog of domain " + domain, e);
        }
    }

    private static String predicate(String column, String parent) {
        return column == null ? "city_id = ?"
                : identifier(column) + " IN (SELECT id FROM " + identifier(parent) + " WHERE city_id = ?)";
    }

    private static List<String> array(String literal) {
        return literal == null ? List.of() : List.of(literal.substring(1, literal.length() - 1).split(","));
    }
}
