package com.zangar.featureflags.registry.application;

import com.zangar.featureflags.registry.infrastructure.ShardRegistryRepository;
import io.micrometer.core.instrument.Gauge;
import io.micrometer.core.instrument.MeterRegistry;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnWebApplication;
import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.EnableScheduling;
import org.springframework.scheduling.annotation.Scheduled;

/**
 * City moves as the registry journals them (docs/database/MONITORING.md). Only the registry owner can see them. Tags are
 * the domain code and the migration status; no city or migration id.
 */
@Configuration(proxyBeanMethods = false)
@ConditionalOnWebApplication
@EnableScheduling
class CityMoveMetrics {
    /** The statuses of an unfinished move (uq_shard_migration_active). */
    static final List<String> OPEN = List.of("COPYING", "FENCED", "VERIFIED", "FAILED");
    private static final Logger LOG = LoggerFactory.getLogger(CityMoveMetrics.class);

    private final ShardRegistryRepository registry;
    private final MeterRegistry meters;
    private final Map<String, Double> values = new ConcurrentHashMap<>();
    private final List<String> series = new ArrayList<>();
    private volatile double up = Double.NaN;

    CityMoveMetrics(ShardRegistryRepository registry, MeterRegistry meters) {
        this.registry = registry;
        this.meters = meters;
        Gauge.builder("zangar.city.move.up", this, m -> m.up)
                .description("1 when the last read of the move journal succeeded").register(meters);
    }

    @Scheduled(initialDelayString = "${zangar.registry.metrics-initial-delay:PT10S}",
            fixedDelayString = "${zangar.registry.metrics-interval:PT60S}")
    synchronized void sample() {
        try {
            List<String> domains = registry.domains();
            var open = registry.openMoves();
            var routes = registry.movingRoutes();
            // Everything not in the answer is zero now.
            series.forEach(key -> values.put(key, 0d));
            for (String domain : domains) {
                for (String status : OPEN) {
                    set("zangar.city.move.open", domain, status, 0);
                    set("zangar.city.move.open.seconds", domain, status, 0);
                }
                set("zangar.city.move.closed.seconds", domain, null, 0);
                set("zangar.city.move.orphaned.routes", domain, null, 0);
            }
            open.forEach(move -> {
                set("zangar.city.move.open", move.domain(), move.status(), move.count());
                set("zangar.city.move.open.seconds", move.domain(), move.status(), move.oldestSeconds());
            });
            routes.forEach(route -> {
                set("zangar.city.move.closed.seconds", route.domain(), null, route.oldestSeconds());
                set("zangar.city.move.orphaned.routes", route.domain(), null, route.orphaned());
            });
            up = 1;
        } catch (RuntimeException e) {
            // The last values stay; database messages can quote values.
            up = 0;
            LOG.warn("city move metrics could not be read: {}", e.getClass().getSimpleName());
        }
    }

    private void set(String name, String domain, String status, double value) {
        String key = name + '|' + domain + '|' + status;
        if (values.put(key, value) == null) {
            series.add(key);
            var gauge = Gauge.builder(name, values, v -> v.get(key)).tag("domain", domain);
            if (status != null) {
                gauge.tag("status", status);
            }
            gauge.register(meters);
        }
    }
}
