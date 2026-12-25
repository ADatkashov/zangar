package com.zangar.homeservices.settings.application;

import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.time.OffsetDateTime;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Platform maintenance state (slot 117): a manual switch plus an optional planned window. Maintenance is in force when the
 * switch is on or now is inside the window; the gate keeps a 5 second cache and fails open if the database cannot be read.
 */
@Service
public class MaintenanceService {
    public record Window(String startsAt, String endsAt, String reason) {}

    public record JournalEntry(String at, String action, String actor) {}

    public record State(boolean enabled, boolean windowActive, boolean inForce, String message, Window window, String updatedAt, String updatedBy,
                        List<JournalEntry> journal) {}

    /** Snapshot used by the request gate. */
    public record Gate(boolean inForce, String message, OffsetDateTime until) {}

    static final long CACHE_MS = 5_000;
    private static final Gate OPEN = new Gate(false, null, null);

    private final JdbcClient jdbc;
    private final Clock clock;
    private volatile Gate cached = OPEN;
    private volatile long cachedAt;

    MaintenanceService(JdbcClient jdbc, Clock clock) {
        this.jdbc = jdbc;
        this.clock = clock;
    }

    /** Used by the filter on every API request. */
    public Gate gate() {
        long now = System.currentTimeMillis();
        if (now - cachedAt < CACHE_MS) return cached;
        try {
            cached = load();
        } catch (RuntimeException e) {
            cached = OPEN; // never take the platform down because the switch cannot be read
        }
        cachedAt = now;
        return cached;
    }

    private void invalidate() {
        cachedAt = 0;
    }

    private record Row(boolean enabled, String message, OffsetDateTime from, OffsetDateTime to, String reason, OffsetDateTime updatedAt, String updatedBy) {}

    private Row row() {
        return jdbc.sql("SELECT enabled, message, window_starts_at, window_ends_at, window_reason, updated_at, updated_by FROM platform_maintenance WHERE id = 1")
                .query((rs, n) -> new Row(rs.getBoolean(1), rs.getString(2), rs.getObject(3, OffsetDateTime.class), rs.getObject(4, OffsetDateTime.class),
                        rs.getString(5), rs.getObject(6, OffsetDateTime.class), rs.getString(7))).single();
    }

    private Gate load() {
        Row r = row();
        OffsetDateTime now = OffsetDateTime.now(clock);
        boolean window = r.from() != null && !now.isBefore(r.from()) && now.isBefore(r.to());
        return new Gate(r.enabled() || window, r.message(), window && !r.enabled() ? r.to() : null);
    }

    @Transactional(readOnly = true)
    public State state() {
        Row r = row();
        OffsetDateTime now = OffsetDateTime.now(clock);
        boolean window = r.from() != null && !now.isBefore(r.from()) && now.isBefore(r.to());
        List<JournalEntry> journal = jdbc.sql("""
                SELECT created_at, action, actor_subject FROM control_configuration_event WHERE action LIKE 'settings.maintenance.%'
                ORDER BY id DESC LIMIT 20""")
                .query((rs, n) -> new JournalEntry(rs.getObject(1, OffsetDateTime.class).toString(), rs.getString(2), rs.getString(3))).list();
        return new State(r.enabled(), window, r.enabled() || window, r.message(),
                r.from() == null ? null : new Window(r.from().toString(), r.to().toString(), r.reason()),
                r.updatedAt().toString(), r.updatedBy(), journal);
    }

    @Transactional
    public void setMode(String actor, boolean enabled, String message) {
        String m = message == null || message.isBlank() ? null : message.strip();
        if (m != null && m.length() > 300) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_message", "Message is too long");
        jdbc.sql("UPDATE platform_maintenance SET enabled = :e, message = :m, updated_by = :a, updated_at = current_timestamp WHERE id = 1")
                .param("e", enabled).param("m", m).param("a", actor).update();
        invalidate();
    }

    @Transactional
    public void setWindow(String actor, OffsetDateTime from, OffsetDateTime to, String reason) {
        if (from == null || to == null || !to.isAfter(from) || Duration.between(from, to).toHours() > 24) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_window", "The window must end after it starts and last at most 24 hours");
        }
        if (!to.isAfter(OffsetDateTime.now(clock))) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_window", "The window is already over");
        if (reason == null || !reason.matches("planned_update|database|infrastructure|other")) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_reason", "Unknown maintenance reason");
        }
        jdbc.sql("UPDATE platform_maintenance SET window_starts_at = :f, window_ends_at = :t, window_reason = :r, updated_by = :a, updated_at = current_timestamp WHERE id = 1")
                .param("f", from).param("t", to).param("r", reason).param("a", actor).update();
        invalidate();
    }

    @Transactional
    public void clearWindow(String actor) {
        jdbc.sql("UPDATE platform_maintenance SET window_starts_at = NULL, window_ends_at = NULL, window_reason = NULL, updated_by = :a, updated_at = current_timestamp WHERE id = 1")
                .param("a", actor).update();
        invalidate();
    }
}
