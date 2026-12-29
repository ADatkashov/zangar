package com.zangar.dbrouting.admin;

import java.util.UUID;
import javax.sql.DataSource;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DataSourceTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/** Maintains {@code route_fence} rows on a shard. Each change waits for in-flight writers to finish. */
public final class ShardFence {
    public enum State { OPEN, FENCED, IMPORTING, MOVED }

    private ShardFence() { }

    public static void set(DataSource shard, String domain, UUID cityId, long version, State state, UUID migration) {
        int changed = new JdbcTemplate(shard).update("""
                INSERT INTO route_fence AS f (domain_code, city_id, routing_version, state, migration_id)
                VALUES (?, ?, ?, ?, ?)
                ON CONFLICT (domain_code, city_id) DO UPDATE SET routing_version = excluded.routing_version,
                    state = excluded.state, migration_id = excluded.migration_id, updated_at = current_timestamp
                WHERE f.routing_version <= excluded.routing_version""",
                domain, cityId, version, state.name(), migration);
        if (changed != 1) {
            throw new IllegalStateException("shard fence already has a newer version than " + version);
        }
    }

    /** Marks a city that another shard owns, unless this shard already knows it. */
    public static void disown(DataSource shard, String domain, UUID cityId) {
        new JdbcTemplate(shard).update("INSERT INTO route_fence (domain_code, city_id, routing_version, state) "
                + "VALUES (?, ?, 0, 'MOVED') ON CONFLICT DO NOTHING", domain, cityId);
    }

    /** Closes a destination that will not take ownership; keeps whatever version the row has. */
    public static void abandon(DataSource shard, String domain, UUID cityId, long version) {
        JdbcTemplate jdbc = new JdbcTemplate(shard);
        new TransactionTemplate(new DataSourceTransactionManager(shard)).executeWithoutResult(tx -> {
            // Same lock order as writers (advisory, then row); a plain UPDATE would take the row first.
            jdbc.query("SELECT pg_advisory_xact_lock(zr_fence_key(?, ?))", rs -> { }, domain, cityId);
            jdbc.update("""
                    UPDATE route_fence SET state = 'MOVED', migration_id = NULL, routing_version = ?,
                        updated_at = current_timestamp
                    WHERE domain_code = ? AND city_id = ? AND routing_version <= ?""",
                    version, domain, cityId, version);
        });
    }
}
