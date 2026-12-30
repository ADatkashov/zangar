package com.zangar.homeservices.shared;

import com.zangar.dbrouting.domain.DomainRouting;
import java.sql.Array;
import java.sql.Connection;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicLong;
import javax.sql.DataSource;
import io.micrometer.core.instrument.Gauge;
import io.micrometer.core.instrument.MeterRegistry;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DataSourceTransactionManager;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Sends the primary shard's changes of company-level and person-level rows to the read copies on other shards
 * (V101). It does anything only on a database that has registered peers, so on a single shard it reads one empty table.
 * A change leaves the queue after the peer committed it; applying it twice gives the same row.
 */
@Component
@ConditionalOnProperty(name = "zangar.routing.enabled", havingValue = "true")
public class ReadCopySync {
    private static final Logger LOG = LoggerFactory.getLogger(ReadCopySync.class);
    /** One batch is one snapshot of the primary; a longer queue is drained over the next rounds. */
    private static final int BATCH = 5000;

    private final ObjectProvider<DomainRouting> routing;
    private final JdbcTemplate primary;
    private final TransactionTemplate transaction;
    private final Shards shards;
    private final MeterRegistry meters;
    /** Changes still queued for a peer after the last round. */
    private final Map<String, AtomicLong> queued = new ConcurrentHashMap<>();

    private record Change(long id, String table, String key, String row) { }

    ReadCopySync(ObjectProvider<DomainRouting> routing, ObjectProvider<DataSource> dataSource, Shards shards,
                 MeterRegistry meters) {
        this.meters = meters;
        this.shards = shards;
        this.routing = routing;
        DataSource source = dataSource.getIfAvailable();
        this.primary = source == null ? null : new JdbcTemplate(source);
        this.transaction = source == null ? null : new TransactionTemplate(new DataSourceTransactionManager(source));
    }

    @Scheduled(initialDelayString = "${zangar.routing.replication}", fixedDelayString = "${zangar.routing.replication}")
    void sweep() {
        if (routing.getIfAvailable() == null) {
            return;
        }
        List<String> peers = primary.queryForList("SELECT peer FROM home_replica_peer", String.class);
        queued.forEach((peer, size) -> {
            if (!peers.contains(peer)) {
                size.set(0);
            }
        });
        for (String peer : peers) {
            try {
                send(peer);
            } catch (RuntimeException e) {
                // Database messages can quote row values.
                LOG.warn("read copy of shard {} is behind: {}", peer, e.getClass().getSimpleName());
            }
            measure(peer);
        }
    }

    private void measure(String peer) {
        queued.computeIfAbsent(peer, code -> {
            var size = new AtomicLong();
            Gauge.builder("zangar.routing.replica.queue", size, AtomicLong::get).tag("peer", code).register(meters);
            return size;
        }).set(primary.queryForObject("SELECT count(*) FROM home_replica_queue WHERE peer = ?", Long.class, peer));
    }

    /** One batch to one peer; the number of changes sent. */
    public int send(String peer) {
        return shards.onPrimary(() -> sendFromPrimary(peer));
    }

    private int sendFromPrimary(String peer) {
        DataSource other = routing.getObject().peerDataSource(peer);
        JdbcTemplate target = new JdbcTemplate(other);
        TransactionTemplate apply = new TransactionTemplate(new DataSourceTransactionManager(other));
        return transaction.execute(tx -> {
            List<Change> changes = primary.query("SELECT id, table_name, row_key::text, row_data::text "
                    + "FROM home_replica_pending(?, ?)", (row, n) -> new Change(row.getLong(1), row.getString(2),
                    row.getString(3), row.getString(4)), peer, BATCH);
            if (changes.isEmpty()) {
                return 0;
            }
            // Removals first, so that a value freed by one row can be taken by another.
            List<Change> ordered = new ArrayList<>(changes);
            ordered.sort(Comparator.comparing((Change c) -> c.row() != null).thenComparingLong(Change::id));
            apply.executeWithoutResult(there -> ordered.forEach(c -> target.query(
                    "SELECT home_replica_apply(?, ?::jsonb, ?::jsonb)", rs -> { }, c.table(), c.key(), c.row())));
            primary.query("SELECT home_replica_done(?)",
                    statement -> statement.setArray(1, ids(statement.getConnection(), changes)), rs -> { });
            return changes.size();
        });
    }

    private static Array ids(Connection connection, List<Change> changes) throws SQLException {
        return connection.createArrayOf("bigint", changes.stream().map(Change::id).toArray());
    }
}
