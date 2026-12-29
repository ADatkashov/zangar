package com.zangar.dbrouting.migration;

import javax.sql.DataSource;

/**
 * One database to migrate. {@code domain} is null for the platform database and otherwise selects that
 * domain's locations, which are never applied anywhere else. {@code database} identifies the physical
 * database (its JDBC URL) so that one database cannot be declared for two domains.
 */
public record MigrationTarget(String name, String domain, String database, DataSource dataSource) {
    public static MigrationTarget platform(String name, String database, DataSource dataSource) {
        return new MigrationTarget(name, null, database, dataSource);
    }

    public static MigrationTarget shard(String name, String domain, String database, DataSource dataSource) {
        return new MigrationTarget(name, java.util.Objects.requireNonNull(domain), database, dataSource);
    }
}
