package com.zangar.homeservices.partitions.infrastructure;

import java.util.List;
import java.util.Map;
import java.util.concurrent.atomic.AtomicLong;
import java.util.function.Function;
import java.util.stream.Collectors;
import io.micrometer.core.instrument.Counter;
import io.micrometer.core.instrument.Gauge;
import io.micrometer.core.instrument.MeterRegistry;
import com.zangar.homeservices.shared.Shards;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.scheduling.annotation.EnableScheduling;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * Keeps monthly partitions of the append-only history tables ahead of time (docs/database/PARTITIONING.md).
 * The runtime role has no DDL: everything goes through the SECURITY DEFINER functions created by the migration.
 * A failure never stops the service; rows of an uncovered month land in the default partition.
 */
@Component
@EnableScheduling
@ConditionalOnProperty(name = "zangar.partitions.enabled", havingValue = "true", matchIfMissing = true)
public class PartitionMaintenance {
    static final List<String> TABLES = List.of("booking_event", "control_audit_log", "mkt_campaign_event", "realtime_event");
    private static final Logger log = LoggerFactory.getLogger(PartitionMaintenance.class);

    private final JdbcClient jdbc;
    /** Null outside a Spring context: the one database of the client. */
    private Shards shards;
    private final MeterRegistry meters;
    private final int monthsAhead;
    private final int realtimeRetentionMonths;
    private final Map<String, AtomicLong> coverage;
    private final Map<String, AtomicLong> defaultRows;

    public PartitionMaintenance(JdbcClient jdbc, MeterRegistry meters,
            @Value("${zangar.partitions.months-ahead:3}") int monthsAhead,
            @Value("${zangar.partitions.realtime-retention-months:0}") int realtimeRetentionMonths) {
        if (monthsAhead < 1 || monthsAhead > 36) {
            throw new IllegalStateException("zangar.partitions.months-ahead must be between 1 and 36");
        }
        this.jdbc = jdbc;
        this.meters = meters;
        this.monthsAhead = monthsAhead;
        this.realtimeRetentionMonths = realtimeRetentionMonths;
        // -1 until the first successful check, so a maintenance that never worked is visible to the alert.
        this.coverage = gauges("zangar.partitions.months.ahead", -1);
        this.defaultRows = gauges("zangar.partitions.default.rows", 0);
        // Registered at zero: increase() in the alert cannot see the first failure of a series that did not exist.
        List.of("create", "retention", "status").forEach(this::failures);
    }

    private Map<String, AtomicLong> gauges(String name, long initial) {
        return TABLES.stream().collect(Collectors.toMap(Function.identity(), table -> {
            var value = new AtomicLong(initial);
            Gauge.builder(name, value, AtomicLong::get).tag("table", table).register(meters);
            return value;
        }));
    }

    @Scheduled(initialDelayString = "${zangar.partitions.initial-delay:PT15S}", fixedDelayString = "${zangar.partitions.interval:PT1H}")
    public void maintain() {
        var codes = shards == null ? java.util.Collections.<String>singletonList(null) : shards.codes();
        Map<String, Long> ahead = new java.util.HashMap<>();
        Map<String, Long> stray = new java.util.HashMap<>();
        for (String code : codes) {
            attempt("status", () -> shards == null ? maintainShard(ahead, stray)
                    : shards.on(code, () -> maintainShard(ahead, stray)));
        }
        // One database that lags or collects stray rows must show, whatever the others report.
        ahead.forEach((table, months) -> coverage.get(table).set(months));
        stray.forEach((table, rows) -> defaultRows.get(table).set(rows));
    }

    private Object maintainShard(Map<String, Long> ahead, Map<String, Long> stray) {
        for (String table : TABLES) {
            attempt("create", () -> jdbc.sql("SELECT partition_ensure_months(:table, :months)")
                    .param("table", table).param("months", monthsAhead).query(Integer.class).single());
        }
        if (realtimeRetentionMonths > 0) {
            attempt("retention", () -> jdbc.sql("SELECT partition_drop_expired('realtime_event', :keep)")
                    .param("keep", realtimeRetentionMonths).query(Integer.class).single());
        }
        return jdbc.sql("SELECT parent, months_ahead, default_rows FROM partition_status()").query((rs, row) -> {
            String table = rs.getString("parent");
            ahead.merge(table, rs.getLong("months_ahead"), Math::min);
            stray.merge(table, rs.getLong("default_rows"), Math::addExact);
            return table;
        }).list();
    }

    @org.springframework.beans.factory.annotation.Autowired
    void shards(Shards shards) {
        this.shards = shards;
    }

    private Counter failures(String operation) {
        return meters.counter("zangar.partitions.failures", "operation", operation);
    }

    private void attempt(String operation, java.util.function.Supplier<Object> work) {
        try {
            work.get();
        } catch (RuntimeException e) {
            failures(operation).increment();
            log.warn("partition maintenance failed: operation={} error={}", operation, e.getClass().getSimpleName());
        }
    }
}
