package com.zangar.featureflags.registry.infrastructure;

import com.zangar.dbrouting.registry.JdbcRegistrySource;
import com.zangar.dbrouting.registry.RegistrySnapshot;
import com.zangar.featureflags.registry.domain.RegistryChange;
import com.zangar.featureflags.registry.domain.RegistryMigration;
import com.zangar.featureflags.registry.domain.RegistryOverview.RouteView;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Objects;
import javax.sql.DataSource;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Read access to the registry tables; the runtime role has no right to change them. */
@Repository
public class ShardRegistryRepository {
    private final JdbcClient jdbc;
    private final JdbcRegistrySource source;

    ShardRegistryRepository(JdbcClient jdbc, DataSource dataSource) {
        this.jdbc = jdbc;
        this.source = new JdbcRegistrySource(dataSource);
    }

    /** A consistent, versioned snapshot of every shard and route. */
    public RegistrySnapshot snapshot() {
        return source.load();
    }

    public boolean domainExists(String domain) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM business_domain WHERE code = :c)").param("c", domain)
                .query(Boolean.class).single();
    }

    public long version() {
        return jdbc.sql("SELECT version FROM registry_version").query(Long.class).single();
    }

    public List<RouteView> routes() {
        return jdbc.sql("""
                SELECT r.domain_code, r.city_id, c.slug, l.code, p.code, r.routing_version, r.state, r.updated_at
                FROM domain_city_route r
                JOIN city c ON c.id = r.city_id
                JOIN logical_shard l ON l.id = r.logical_shard_id
                JOIN physical_shard p ON p.id = l.physical_shard_id
                ORDER BY r.domain_code, c.slug""")
                .query((rs, n) -> new RouteView(rs.getString(1), rs.getString(2), rs.getString(3), rs.getString(4),
                        rs.getString(5), rs.getLong(6), rs.getString(7),
                        rs.getObject(8, OffsetDateTime.class).toString()))
                .list();
    }

    public List<RegistryMigration> migrations(int limit) {
        return jdbc.sql("""
                SELECT m.id, m.domain_code, c.slug, s.code, t.code, m.status, m.started_at, m.finished_at
                FROM shard_migration m
                JOIN city c ON c.id = m.city_id
                JOIN logical_shard s ON s.id = m.source_logical_id
                JOIN logical_shard t ON t.id = m.target_logical_id
                ORDER BY m.started_at DESC, m.id LIMIT :limit""").param("limit", limit)
                .query((rs, n) -> new RegistryMigration(rs.getString(1), rs.getString(2), rs.getString(3),
                        rs.getString(4), rs.getString(5), rs.getString(6),
                        rs.getObject(7, OffsetDateTime.class).toString(),
                        Objects.toString(rs.getObject(8, OffsetDateTime.class), null)))
                .list();
    }

    public List<RegistryChange> changes(int limit) {
        return jdbc.sql("""
                SELECT id, table_name, operation,
                       coalesce(j ->> 'code', j ->> 'slug', (j ->> 'domain_code') || ':' || (j ->> 'city_id'),
                                j ->> 'id'), changed_by, changed_at
                FROM (SELECT *, coalesce(new_row, old_row) AS j FROM registry_audit) a
                ORDER BY id DESC LIMIT :limit""").param("limit", limit)
                .query((rs, n) -> new RegistryChange(rs.getLong(1), rs.getString(2), rs.getString(3), rs.getString(4),
                        rs.getString(5), rs.getObject(6, OffsetDateTime.class).toString()))
                .list();
    }

    /** Unfinished moves of one status in one domain, with the age of the oldest. */
    public record OpenMoves(String domain, String status, long count, double oldestSeconds) { }

    /**
     * Routes of a domain that are closed to writes by a move: how long the longest has been, and how many have no
     * unfinished move that would reopen them.
     */
    public record MovingRoutes(String domain, double oldestSeconds, long orphaned) { }

    public List<String> domains() {
        return jdbc.sql("SELECT code FROM business_domain ORDER BY code").query(String.class).list();
    }

    public List<OpenMoves> openMoves() {
        return jdbc.sql("""
                SELECT domain_code, status, count(*), extract(epoch FROM current_timestamp - min(started_at))
                FROM shard_migration WHERE status IN ('COPYING', 'FENCED', 'VERIFIED', 'FAILED')
                GROUP BY domain_code, status""")
                .query((rs, n) -> new OpenMoves(rs.getString(1), rs.getString(2), rs.getLong(3), rs.getDouble(4)))
                .list();
    }

    public List<MovingRoutes> movingRoutes() {
        // updated_at is when the route last changed: for a MIGRATING route, when writes were closed.
        return jdbc.sql("""
                SELECT r.domain_code, extract(epoch FROM current_timestamp - min(r.updated_at)),
                       count(*) FILTER (WHERE NOT EXISTS (SELECT 1 FROM shard_migration m
                           WHERE m.domain_code = r.domain_code AND m.city_id = r.city_id
                             AND m.status IN ('COPYING', 'FENCED', 'VERIFIED', 'FAILED')))
                FROM domain_city_route r WHERE r.state = 'MIGRATING' GROUP BY r.domain_code""")
                .query((rs, n) -> new MovingRoutes(rs.getString(1), rs.getDouble(2), rs.getLong(3))).list();
    }
}
