package com.zangar.homeservices.shared;

import com.zangar.dbrouting.RoutingException;
import com.zangar.dbrouting.domain.DomainRouting;
import com.zangar.dbrouting.registry.CityIds;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.function.Consumer;
import java.util.function.Supplier;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.dao.DataAccessException;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;

/**
 * Chooses the home shard of a piece of work (ADR-024, docs/database/SHARD_ROUTING.md). With routing off, a pinned
 * instance, or one shard in the snapshot, everything runs on the only database. With several shards nothing is
 * guessed: work goes to the shard that the registry gives the data's city, or fails.
 */
@Component
public class Shards {
    private final ObjectProvider<DomainRouting> routing;

    Shards(ObjectProvider<DomainRouting> routing) {
        this.routing = routing;
    }

    public boolean several() {
        DomainRouting router = routing.getIfAvailable();
        return router != null && router.sharded();
    }

    public DomainRouting router() {
        return routing.getObject();
    }

    /** Every shard, the primary first; a single null stands for the only database. */
    public List<String> codes() {
        return several() ? router().shardCodes() : java.util.Collections.singletonList(null);
    }

    /** The shard this thread works on; only while {@link #several()}. */
    public String current() {
        return router().boundShard().orElseThrow(
                () -> new RoutingException.RouteContextViolation("no shard is bound to this thread"));
    }

    public String primary() {
        return router().primaryShard();
    }

    public <T> T on(String code, Supplier<T> work) {
        return code == null ? work.get() : router().on(code, work);
    }

    public <T> T onPrimary(Supplier<T> work) {
        return several() ? on(primary(), work) : work.get();
    }

    /** The work once per shard. A shard that cannot answer fails the whole call: a partial result looks complete. */
    public <T> List<T> each(Supplier<T> work) {
        List<T> results = new ArrayList<>();
        for (String code : codes()) {
            results.add(on(code, work));
        }
        return results;
    }

    /** A background job on every shard: one shard's failure is reported and does not stop the others. */
    public void everyShard(Runnable job, Consumer<RuntimeException> failed) {
        for (String code : codes()) {
            try {
                on(code, () -> {
                    job.run();
                    return null;
                });
            } catch (RuntimeException e) {
                failed.accept(e);
            }
        }
    }

    public String shardOfCity(String slug) {
        return router().shardOfCity(CityIds.of(slug));
    }

    /**
     * The first shard, primary first, where the query returns a row. City tables show a shard only the cities it
     * serves (V102), so a retained copy never matches. When nothing is found and a shard could not be asked, the answer
     * is unknown and the call fails.
     */
    public Optional<String> find(String query, Object... params) {
        RuntimeException failure = null;
        for (String code : codes()) {
            try {
                if (!JdbcClient.create(router().sideDataSource(code)).sql(query).params(params)
                        .query((rs, i) -> 0).list().isEmpty()) {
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

    /** One value from the primary shard, the owner of company and person data. */
    public Optional<String> primaryValue(String query, Object... params) {
        return JdbcClient.create(router().sideDataSource(primary())).sql(query).params(params)
                .query((rs, i) -> Optional.ofNullable(rs.getString(1))).list().stream().findFirst()
                .flatMap(value -> value);
    }
}
