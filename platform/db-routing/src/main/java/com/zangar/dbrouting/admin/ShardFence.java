package com.zangar.dbrouting.admin;

import java.util.UUID;
import javax.sql.DataSource;
import org.springframework.jdbc.core.JdbcTemplate;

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

    /** Closes a destination that will not take ownership; keeps whatever version the row has. */
    public static void abandon(DataSource shard, String domain, UUID cityId, long version) {
        new JdbcTemplate(shard).update("""
                UPDATE route_fence SET state = 'MOVED', migration_id = NULL, routing_version = ?,
                    updated_at = current_timestamp
                WHERE domain_code = ? AND city_id = ? AND routing_version <= ?""", version, domain, cityId, version);
    }
}
