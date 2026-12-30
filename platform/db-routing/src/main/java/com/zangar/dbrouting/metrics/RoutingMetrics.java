package com.zangar.dbrouting.metrics;

import com.zangar.dbrouting.domain.DomainRouting;
import com.zangar.dbrouting.domain.RoutingSignals;
import com.zangar.dbrouting.registry.RegistrySnapshot.PhysicalShard;
import com.zangar.dbrouting.routing.ShardPools;
import io.micrometer.core.instrument.Counter;
import io.micrometer.core.instrument.Gauge;
import io.micrometer.core.instrument.MeterRegistry;
import io.micrometer.core.instrument.binder.MeterBinder;
import java.sql.Connection;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.time.Clock;
import java.time.Duration;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.Executors;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.TimeUnit;
import java.util.function.ToDoubleFunction;
import java.util.stream.Collectors;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

/**
 * Meters of a routed domain service (docs/database/MONITORING.md). Tags hold shard codes from the signed registry and
 * fixed words from code: never a city, subject, id or message. Pool meters use the Hikari names, so the pool alert of
 * the shared stack applies to them.
 *
 * <p>Failures, pools and registry state are read from memory. Shard reachability and schema versions need a query,
 * sampled on a timer of its own so that it keeps running when the registry or a shard does not answer.
 */
public final class RoutingMetrics implements MeterBinder, AutoCloseable {
    private static final Logger LOG = LoggerFactory.getLogger(RoutingMetrics.class);
    private static final List<String> SHARD_REASONS = List.of(ShardPools.UNREACHABLE, ShardPools.COOLING_DOWN,
            ShardPools.EXHAUSTED, "identity_check", "stale_route", "route_not_available", "fence_rejected");
    private static final List<String> GENERAL_REASONS = List.of("route_unroutable", "route_not_available",
            "registry_unavailable", "stale_route", "context_violation", "fence_rejected", "other");

    /** In the order of {@link DomainRouting#allPools()}. */
    private static final List<String> USES = List.of("main", "side", "lock");

    private record ShardState(double up, double version, double failed) { }

    private static final ShardState UNKNOWN = new ShardState(Double.NaN, Double.NaN, Double.NaN);

    private final DomainRouting routing;
    private final Clock clock;
    private final Map<String, ShardState> states = new ConcurrentHashMap<>();
    private final Set<String> registered = ConcurrentHashMap.newKeySet();
    private volatile MeterRegistry registry;
    private ScheduledExecutorService timer;

    public RoutingMetrics(DomainRouting routing, Clock clock) {
        this.routing = routing;
        this.clock = clock;
    }

    @Override
    public void bindTo(MeterRegistry meters) {
        this.registry = meters;
        GENERAL_REASONS.forEach(reason -> failures(RoutingSignals.NO_SHARD, reason));
        routing.signals().listen((shard, reason) -> failures(shard, reason).increment());
        Gauge.builder("zangar.routing.registry.degraded", routing, r -> r.registry().degraded() ? 1 : 0)
                .description("1 after the last refresh of the registry snapshot failed").register(meters);
        Gauge.builder("zangar.routing.registry.expires.seconds", routing, r -> r.registry().expiresAt()
                        .map(at -> (double) Duration.between(clock.instant(), at).toSeconds()).orElse(Double.NaN))
                .description("Time until the cached snapshot routes nothing").register(meters);
        Gauge.builder("zangar.routing.registry.version", routing, r -> r.registry().version().isPresent()
                ? r.registry().version().getAsLong() : Double.NaN).register(meters);
        registerShards();
    }

    private Counter failures(String shard, String reason) {
        return registry.counter("zangar.routing.failures", "shard", shard, "reason", reason);
    }

    private List<PhysicalShard> registerShards() {
        List<PhysicalShard> shards;
        try {
            shards = routing.registry().snapshot().shards();
        } catch (RuntimeException e) {
            // Without a usable snapshot the registry gauges and the failure counter say so.
            LOG.warn("routing metrics have no registry snapshot: {}", e.getClass().getSimpleName());
            return List.of();
        }
        Set<String> present = shards.stream().map(PhysicalShard::code).collect(Collectors.toSet());
        states.keySet().forEach(code -> {
            if (!present.contains(code)) {
                states.put(code, UNKNOWN);
            }
        });
        for (PhysicalShard shard : shards) {
            String code = shard.code();
            if (!registered.add(code)) {
                continue;
            }
            states.putIfAbsent(code, UNKNOWN);
            SHARD_REASONS.forEach(reason -> failures(code, reason));
            shardGauge("zangar.routing.shard.up", code, ShardState::up);
            shardGauge("zangar.db.schema.version", code, ShardState::version);
            shardGauge("zangar.db.schema.failed", code, ShardState::failed);
            for (String use : USES) {
                poolGauge("hikaricp.connections.active", code, use, ShardPools.Usage::active);
                poolGauge("hikaricp.connections.idle", code, use, ShardPools.Usage::idle);
                poolGauge("hikaricp.connections.pending", code, use, ShardPools.Usage::pending);
                Gauge.builder("hikaricp.connections.max", () -> usage(code, use)
                                .map(ShardPools.Usage::max).orElse(shard.poolMaxSize()))
                        .tag("pool", pool(code, use)).register(registry);
            }
        }
        return shards;
    }

    private void shardGauge(String name, String code, ToDoubleFunction<ShardState> value) {
        Gauge.builder(name, () -> value.applyAsDouble(states.get(code))).tag("shard", code).register(registry);
    }

    private void poolGauge(String name, String code, String use, java.util.function.ToIntFunction<ShardPools.Usage> of) {
        Gauge.builder(name, () -> usage(code, use).map(of::applyAsInt).orElse(0))
                .tag("pool", pool(code, use)).register(registry);
    }

    private static String pool(String code, String use) {
        return "shard-" + code + "-" + use;
    }

    private java.util.Optional<ShardPools.Usage> usage(String code, String use) {
        return routing.allPools().get(USES.indexOf(use)).usage().stream().filter(u -> u.shard().equals(code))
                .findFirst();
    }

    /** Asks every shard of the snapshot whether it answers and which schema it has. */
    public void sample() {
        if (registry == null) {
            return;
        }
        for (PhysicalShard shard : registerShards()) {
            states.put(shard.code(), probe(shard.code()));
        }
    }

    private ShardState probe(String code) {
        try (Connection connection = routing.sideDataSource(code).getConnection();
             Statement statement = connection.createStatement()) {
            // A shard without the function (shared migration V5 not applied) is up with an unknown version.
            double version = Double.NaN;
            double failed = Double.NaN;
            try (ResultSet found = statement.executeQuery("SELECT to_regprocedure('public.zr_schema_state()')")) {
                if (!found.next() || found.getString(1) == null) {
                    return new ShardState(1, version, failed);
                }
            }
            try (ResultSet rows = statement.executeQuery("SELECT version, failed FROM public.zr_schema_state()")) {
                if (rows.next() && rows.getObject(1) != null) {
                    version = rows.getLong(1);
                    failed = rows.getLong(2);
                }
            }
            return new ShardState(1, version, failed);
        } catch (SQLException | RuntimeException e) {
            // Database messages can quote values.
            LOG.warn("shard {} did not answer the metrics probe: {}", code, e.getClass().getSimpleName());
            return new ShardState(0, Double.NaN, Double.NaN);
        }
    }

    /** Samples repeatedly until closed. */
    public synchronized void start(Duration interval) {
        if (timer != null) {
            return;
        }
        timer = Executors.newSingleThreadScheduledExecutor(Thread.ofPlatform().daemon().name("routing-metrics").factory());
        timer.scheduleWithFixedDelay(() -> {
            try {
                sample();
            } catch (RuntimeException e) {
                LOG.warn("routing metrics sample failed: {}", e.getClass().getSimpleName());
            }
        }, Math.min(5000, interval.toMillis()), interval.toMillis(), TimeUnit.MILLISECONDS);
    }

    @Override
    public synchronized void close() {
        if (timer != null) {
            timer.shutdownNow();
            timer = null;
        }
    }
}
