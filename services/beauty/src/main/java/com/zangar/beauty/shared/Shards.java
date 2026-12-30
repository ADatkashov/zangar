package com.zangar.beauty.shared;

import com.zangar.dbrouting.RoutingException;
import com.zangar.dbrouting.domain.DomainRouting;
import com.zangar.dbrouting.registry.CityIds;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.function.Supplier;
import javax.sql.DataSource;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.dao.DataAccessException;
import org.springframework.dao.DataAccessResourceFailureException;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/**
 * Chooses the Beauty shard of a piece of work (ADR-024, docs/database/SHARD_ROUTING.md). With routing off, or while the
 * snapshot lists one shard, every method simply runs the work on the only database. With several shards nothing is
 * guessed: work goes to the shard that the registry gives the data's city, or fails.
 */
@Component
public class Shards {
    private final ObjectProvider<DomainRouting> routing;
    private final JdbcClient jdbc;

    public Shards(ObjectProvider<DomainRouting> routing, JdbcClient jdbc) {
        this.routing = routing;
        this.jdbc = jdbc;
    }

    public boolean several() {
        DomainRouting router = routing.getIfAvailable();
        return router != null && router.sharded();
    }

    private DomainRouting router() {
        return routing.getObject();
    }

    /** Every shard, the primary first. Only meaningful while {@link #several()}. */
    public List<String> codes() {
        return router().shardCodes();
    }

    public String primary() {
        return router().primaryShard();
    }

    public String current() {
        return router().boundShard().orElseThrow(
                () -> new RoutingException.RouteContextViolation("no shard is bound to this thread"));
    }

    public <T> T on(String code, Supplier<T> work) {
        return router().on(code, work);
    }

    /** The work once per shard. A shard that cannot answer fails the whole call: a partial list would look complete. */
    public <T> List<T> each(Supplier<T> work) {
        if (!several()) {
            return java.util.Collections.singletonList(work.get());
        }
        List<T> results = new ArrayList<>();
        for (String code : codes()) {
            results.add(on(code, work));
        }
        return results;
    }

    /** A background job on every shard: one shard's failure is reported and does not stop the others. */
    public void everyShard(Runnable job, java.util.function.Consumer<RuntimeException> failed) {
        List<String> codes = several() ? codes() : java.util.Collections.singletonList(null);
        for (String code : codes) {
            try {
                if (code == null) {
                    job.run();
                } else {
                    on(code, () -> {
                        job.run();
                        return null;
                    });
                }
            } catch (RuntimeException e) {
                failed.accept(e);
            }
        }
    }

    public <T> T onPrimary(Supplier<T> work) {
        return several() ? on(primary(), work) : work.get();
    }

    /** A city without a route belongs to no shard: the request fails instead of reading one. */
    public <T> T city(String slug, Supplier<T> work) {
        return several() ? on(router().shardOfCity(CityIds.of(slug)), work) : work.get();
    }

    /** The shard owning the rows the query finds (it selects their city_id), or the primary when no shard has one. */
    public <T> T owner(String cityQuery, Supplier<T> work, Object... params) {
        return several() ? on(find(cityQuery, params).orElse(primary()), work) : work.get();
    }

    /**
     * The shard that owns a row matched by {@code cityQuery}. Retained copies left behind by a move are ignored: a row
     * counts only on the shard the registry gives its city. When nothing is found and a shard could not be asked, the
     * answer is unknown and the call fails.
     */
    public Optional<String> find(String cityQuery, Object... params) {
        RuntimeException failure = null;
        for (String code : codes()) {
            try {
                var elsewhere = router().citiesOutside(code);
                boolean owned = client(code).sql(cityQuery).params(params).query((rs, i) -> Optional.ofNullable(
                        rs.getObject(1, UUID.class))).list().stream()
                        .anyMatch(city -> city.map(id -> !elsewhere.contains(id)).orElse(code.equals(primary())));
                if (owned) {
                    return Optional.of(code);
                }
            } catch (RoutingException e) {
                failure = e;
            } catch (DataAccessException e) {
                failure = new RoutingException.ShardUnavailable("shard " + code + " could not be asked", e);
            }
        }
        if (failure != null) {
            throw failure;
        }
        return Optional.empty();
    }

    /**
     * A {@code uuid[]} literal of the cities the current shard does not own, so that list queries skip the retained
     * copies of moved cities. Empty with one shard.
     */
    public String elsewhere() {
        return several() ? elsewhere(current()) : "{}";
    }

    public String elsewhere(String code) {
        return "{" + String.join(",", router().citiesOutside(code).stream().map(UUID::toString).toList()) + "}";
    }

    /** One shard outside any open transaction. */
    public DataSource side(String code) {
        return router().sideDataSource(code);
    }

    public JdbcClient client(String code) {
        return JdbcClient.create(side(code));
    }

    /**
     * Global tables (operators, devices, invite failures) live on the primary shard. With one database this is the
     * ordinary client, which joins the caller's transaction.
     */
    public JdbcClient global() {
        return several() ? client(primary()) : jdbc;
    }

    /** Serializes work across shards and instances: an advisory lock on the primary held while the work runs. */
    public <T> T locked(String key, Supplier<T> work) {
        if (!several()) {
            return work.get();
        }
        try (Connection lock = acquire(key)) {
            try {
                return work.get();
            } finally {
                lock.commit();
            }
        } catch (SQLException e) {
            throw new DataAccessResourceFailureException("cross-shard lock failed", e);
        }
    }

    /** The same lock, released when the caller's transaction ends. */
    public void lockUntilCompletion(String key) {
        if (!several()) {
            return;
        }
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            throw new IllegalStateException("a lock until completion needs a transaction");
        }
        Connection lock = acquire(key);
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCompletion(int status) {
                try (lock) {
                    lock.commit();
                } catch (SQLException e) {
                    // Closing returns the connection, and its pool rolls the transaction back.
                }
            }
        });
    }

    private Connection acquire(String key) {
        Connection connection = null;
        try {
            connection = router().lockDataSource().getConnection();
            connection.setAutoCommit(false);
            try (PreparedStatement lock = connection.prepareStatement(
                    "SELECT pg_advisory_xact_lock(hashtextextended(?, 0))")) {
                lock.setString(1, key);
                lock.execute();
            }
            return connection;
        } catch (SQLException e) {
            if (connection != null) {
                try {
                    connection.close();
                } catch (SQLException secondary) {
                    e.addSuppressed(secondary);
                }
            }
            throw new DataAccessResourceFailureException("cross-shard lock failed", e);
        }
    }
}
