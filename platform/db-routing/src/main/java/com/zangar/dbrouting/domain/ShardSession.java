package com.zangar.dbrouting.domain;

import com.zangar.dbrouting.registry.RegistrySnapshot;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;

/** What a new connection has to prove and declare before a domain service uses it. */
final class ShardSession {
    private final String domain;
    /** JDBC URLs whose databases have proved to be shards of this domain. */
    private final Set<String> verified = ConcurrentHashMap.newKeySet();

    ShardSession(String domain) {
        this.domain = domain;
    }

    void verifyIdentity(Connection connection, RegistrySnapshot.PhysicalShard shard) throws SQLException {
        if (verified.contains(shard.jdbcUrl())) {
            return;
        }
        try (PreparedStatement statement = connection.prepareStatement("SELECT domain_code FROM zr_database_identity");
             ResultSet rows = statement.executeQuery()) {
            if (!rows.next() || !domain.equals(rows.getString(1))) {
                throw new SQLException("database of shard " + shard.code() + " does not belong to domain " + domain);
            }
        }
        if (!connection.getAutoCommit()) {
            connection.commit();
        }
        verified.add(shard.jdbcUrl());
    }

    /**
     * Tells the database that a routing service reads it, so that it hides the rows of cities it does not serve
     * (merged lists would show them twice, and stale). A session setting: it holds for the pooled connection.
     */
    static void markRouted(Connection connection) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement("SELECT set_config('zr.routed', 'on', false)")) {
            statement.execute();
        }
        if (!connection.getAutoCommit()) {
            connection.commit();
        }
    }
}
