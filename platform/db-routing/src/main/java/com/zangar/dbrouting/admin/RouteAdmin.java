package com.zangar.dbrouting.admin;

import com.zangar.dbrouting.RoutingException;
import com.zangar.dbrouting.registry.JdbcRegistrySource;
import com.zangar.dbrouting.registry.RegistrySnapshot;
import com.zangar.dbrouting.registry.ShardState;
import java.util.UUID;
import javax.sql.DataSource;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DataSourceTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Platform-owner operations on routes and shard states. The platform row and the shard fence live in two
 * databases, so the fence is changed first: a crash in between leaves writes rejected, never duplicated.
 */
public final class RouteAdmin {
    private final DataSource platform;
    private final ShardConnector shards;
    private final JdbcTemplate jdbc;
    private final TransactionTemplate transaction;

    public RouteAdmin(DataSource platform, ShardConnector shards) {
        this.platform = platform;
        this.shards = shards;
        this.jdbc = new JdbcTemplate(platform);
        this.transaction = new TransactionTemplate(new DataSourceTransactionManager(platform));
    }

    /** First assignment of a city to a logical shard. */
    public void assignRoute(String domain, UUID cityId, UUID logicalShardId) {
        transaction.executeWithoutResult(tx -> {
            UUID physical = jdbc.queryForObject("SELECT physical_shard_id FROM logical_shard "
                    + "WHERE id = ? AND domain_code = ?", UUID.class, logicalShardId, domain);
            RegistrySnapshot.PhysicalShard shard = shard(physical);
            if (shard.state() != ShardState.ACTIVE) {
                throw new RoutingException("new cities are only assigned to ACTIVE shards, not " + shard.state());
            }
            jdbc.update("INSERT INTO domain_city_route (domain_code, city_id, logical_shard_id) VALUES (?, ?, ?)",
                    domain, cityId, logicalShardId);
            ShardFence.set(shards.connect(shard), domain, cityId, 1, ShardFence.State.OPEN, null);
        });
    }

    public void setRouteState(String domain, UUID cityId, ShardState state) {
        if (state == ShardState.MIGRATING) {
            throw new RoutingException("MIGRATING is set by the city migration only");
        }
        transaction.executeWithoutResult(tx -> {
            var route = jdbc.queryForMap("""
                    SELECT r.routing_version, l.physical_shard_id FROM domain_city_route r
                    JOIN logical_shard l ON l.id = r.logical_shard_id
                    WHERE r.domain_code = ? AND r.city_id = ? FOR UPDATE OF r""", domain, cityId);
            requireNoMigration(domain, cityId);
            RegistrySnapshot.PhysicalShard shard = shard((UUID) route.get("physical_shard_id"));
            long next = ((Number) route.get("routing_version")).longValue() + 1;
            ShardFence.set(shards.connect(shard), domain, cityId, next,
                    state.writable() && shard.state().writable() ? ShardFence.State.OPEN : ShardFence.State.FENCED,
                    null);
            jdbc.update("UPDATE domain_city_route SET state = ? WHERE domain_code = ? AND city_id = ?",
                    state.name(), domain, cityId);
        });
    }

    /** A non-writable shard state also fences every city on the shard, so stale caches cannot write. */
    public void setShardState(UUID physicalShardId, ShardState state) {
        transaction.executeWithoutResult(tx -> {
            jdbc.update("UPDATE physical_shard SET state = ? WHERE id = ?", state.name(), physicalShardId);
            var routes = jdbc.queryForList("""
                    SELECT r.domain_code, r.city_id, r.routing_version, r.state FROM domain_city_route r
                    JOIN logical_shard l ON l.id = r.logical_shard_id
                    WHERE l.physical_shard_id = ? FOR UPDATE OF r""", physicalShardId);
            if (routes.isEmpty()) {
                return;
            }
            DataSource shard = shards.connect(shard(physicalShardId));
            for (var route : routes) {
                boolean open = state.writable() && ShardState.valueOf((String) route.get("state")).writable();
                ShardFence.set(shard, (String) route.get("domain_code"), (UUID) route.get("city_id"),
                        ((Number) route.get("routing_version")).longValue(),
                        open ? ShardFence.State.OPEN : ShardFence.State.FENCED, null);
            }
        });
    }

    public void recordShardHealth(UUID physicalShardId, boolean healthy, String detail) {
        jdbc.update("""
                INSERT INTO shard_health VALUES (?, ?, current_timestamp, ?) ON CONFLICT (physical_shard_id)
                DO UPDATE SET healthy = excluded.healthy, checked_at = excluded.checked_at, detail = excluded.detail""",
                physicalShardId, healthy, detail);
    }

    private void requireNoMigration(String domain, UUID cityId) {
        Integer active = jdbc.queryForObject("SELECT count(*) FROM shard_migration WHERE domain_code = ? "
                + "AND city_id = ? AND status IN ('COPYING','FENCED','VERIFIED','FAILED')",
                Integer.class, domain, cityId);
        if (active != 0) {
            throw new RoutingException("a migration of this city is in progress");
        }
    }

    private RegistrySnapshot.PhysicalShard shard(UUID id) {
        return new JdbcRegistrySource(platform).load().shards().stream().filter(s -> s.id().equals(id))
                .findFirst().orElseThrow(() -> new RoutingException.Unroutable("unknown physical shard " + id));
    }
}
