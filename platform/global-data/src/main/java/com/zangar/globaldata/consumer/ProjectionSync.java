package com.zangar.globaldata.consumer;

import com.zangar.globaldata.ChangeFeed;
import com.zangar.globaldata.Envelope;
import io.micrometer.core.instrument.Gauge;
import io.micrometer.core.instrument.MeterRegistry;
import io.micrometer.core.instrument.Tags;
import java.util.List;
import java.util.Objects;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicLong;
import javax.sql.DataSource;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DataSourceTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Keeps one local projection in step with a platform stream. Normal reads apply only newer versions. A
 * resynchronisation (asked for, or forced by a new epoch or a head behind the cursor) re-reads everything, takes the
 * platform as truth and removes what the platform no longer has, without emptying the projection first.
 */
public final class ProjectionSync {
    public static final class UnsupportedVersion extends RuntimeException {
        UnsupportedVersion(Envelope event) {
            super("consumer is older than " + event.type() + " version " + event.schemaVersion());
        }
    }

    private record Cursor(UUID epoch, long position, long generation, boolean recovering) { }

    private final JdbcTemplate jdbc;
    private final TransactionTemplate transaction;
    private final ChangeFeed.Source source;
    private final ProjectionHandler handler;
    private final int pageSize;
    private final AtomicLong lag = new AtomicLong();

    public ProjectionSync(DataSource dataSource, ChangeFeed.Source source, ProjectionHandler handler, int pageSize,
            MeterRegistry meters) {
        this(dataSource, source, handler, pageSize, meters, Tags.empty());
    }

    /** {@code tags} tell apart the gauges of several projections of one stream in one service, one per shard. */
    public ProjectionSync(DataSource dataSource, ChangeFeed.Source source, ProjectionHandler handler, int pageSize,
            MeterRegistry meters, Tags tags) {
        this.jdbc = new JdbcTemplate(dataSource);
        this.transaction = new TransactionTemplate(new DataSourceTransactionManager(dataSource));
        this.source = source;
        this.handler = handler;
        this.pageSize = Math.clamp(pageSize, 1, ChangeFeed.MAX_PAGE);
        Gauge.builder("zangar.global.projection.lag", lag, AtomicLong::get)
                .tags(tags.and("stream", handler.stream())).register(meters);
    }

    /** Reads until the stream has nothing new; returns how many states changed the projection. */
    public int pull() throws Exception {
        jdbc.update("INSERT INTO global_cursor (stream) VALUES (?) ON CONFLICT DO NOTHING", handler.stream());
        int applied = 0;
        while (true) {
            Cursor before = cursor("");
            ChangeFeed.Page page = source.read(handler.stream(), before.position(), pageSize, before.recovering());
            Step step = transaction.execute(tx -> apply(before, page));
            applied += step.applied();
            if (step.done()) {
                return applied;
            }
        }
    }

    /** Starts a full resynchronisation; the next {@link #pull} carries it out and resumes it after a crash. */
    public void resync() {
        transaction.executeWithoutResult(tx -> {
            jdbc.update("INSERT INTO global_cursor (stream) VALUES (?) ON CONFLICT DO NOTHING", handler.stream());
            restart(cursor(" FOR UPDATE").epoch());
        });
    }

    private record Step(int applied, boolean done) { }

    private Step apply(Cursor before, ChangeFeed.Page page) {
        Cursor now = cursor(" FOR UPDATE");
        if (!now.equals(before)) {
            return new Step(0, false); // another worker or a resync moved the cursor; read again
        }
        boolean otherEpoch = now.epoch() != null && !Objects.equals(now.epoch(), page.epoch());
        if (otherEpoch || (!now.recovering() && page.head() < now.position())) {
            restart(page.epoch());
            return new Step(0, false);
        }
        int applied = 0;
        long position = now.position();
        for (ChangeFeed.Change change : page.changes()) {
            applied += apply(change.event(), now) ? 1 : 0;
            position = change.position();
        }
        boolean done = page.changes().isEmpty();
        boolean recovering = now.recovering() && !done;
        if (now.recovering() && done) {
            removeOrphans(now.generation());
        }
        jdbc.update("UPDATE global_cursor SET epoch = ?, position = ?, recovering = ? WHERE stream = ?",
                page.epoch(), position, recovering, handler.stream());
        lag.set(Math.max(page.head() - position, 0));
        return new Step(applied, done);
    }

    private boolean apply(Envelope event, Cursor cursor) {
        if (event.schemaVersion() > handler.maxSchemaVersion()) {
            throw new UnsupportedVersion(event);
        }
        List<Long> held = jdbc.queryForList("SELECT version FROM global_projection WHERE stream = ? AND "
                        + "aggregate_type = ? AND aggregate_id = ? FOR UPDATE", Long.class, handler.stream(),
                event.aggregateType(), event.aggregateId());
        if (!cursor.recovering() && !held.isEmpty() && held.getFirst() >= event.version()) {
            return false;
        }
        if (event.deleted()) {
            handler.remove(event.aggregateType(), event.aggregateId(), jdbc);
        } else {
            handler.upsert(event, jdbc);
        }
        jdbc.update("""
                INSERT INTO global_projection (stream, aggregate_type, aggregate_id, version, deleted, generation)
                VALUES (?, ?, ?, ?, ?, ?) ON CONFLICT (stream, aggregate_type, aggregate_id)
                DO UPDATE SET version = excluded.version, deleted = excluded.deleted,
                    generation = excluded.generation""", handler.stream(), event.aggregateType(),
                event.aggregateId(), event.version(), event.deleted(), cursor.generation());
        return true;
    }

    private void restart(UUID epoch) {
        jdbc.update("UPDATE global_cursor SET epoch = ?, position = 0, generation = generation + 1, "
                + "recovering = true WHERE stream = ?", epoch, handler.stream());
    }

    private void removeOrphans(long generation) {
        jdbc.query("SELECT aggregate_type, aggregate_id FROM global_projection WHERE stream = ? AND generation < ?",
                (rs, i) -> List.of(rs.getString(1), rs.getString(2)), handler.stream(), generation)
                .forEach(key -> handler.orphan(key.get(0), key.get(1), jdbc));
        jdbc.update("DELETE FROM global_projection WHERE stream = ? AND generation < ?", handler.stream(),
                generation);
    }

    private Cursor cursor(String lock) {
        return jdbc.queryForObject("SELECT * FROM global_cursor WHERE stream = ?" + lock,
                (rs, i) -> new Cursor(rs.getObject("epoch", UUID.class), rs.getLong("position"),
                        rs.getLong("generation"), rs.getBoolean("recovering")), handler.stream());
    }
}
