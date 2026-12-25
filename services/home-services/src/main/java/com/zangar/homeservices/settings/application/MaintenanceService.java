package com.zangar.homeservices.settings.application;

import com.zangar.homeservices.settings.application.MaintenanceModels.JournalEntry;
import com.zangar.homeservices.settings.application.MaintenanceModels.Row;
import com.zangar.homeservices.settings.application.MaintenanceModels.State;
import com.zangar.homeservices.settings.application.MaintenanceModels.Window;
import com.zangar.homeservices.settings.infrastructure.MaintenanceRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.time.OffsetDateTime;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Platform maintenance state (slot 117): a manual switch plus an optional planned window. Maintenance is in force when the
 * switch is on or now is inside the window; the gate keeps a 5 second cache and fails open if the database cannot be read.
 */
@Service
public class MaintenanceService {
    /** Snapshot used by the request gate. */
    public record Gate(boolean inForce, String message, OffsetDateTime until) {}

    static final long CACHE_MS = 5_000;
    private static final Gate OPEN = new Gate(false, null, null);

    private final MaintenanceRepository repository;
    private final Clock clock;
    private volatile Gate cached = OPEN;
    private volatile long cachedAt;

    MaintenanceService(MaintenanceRepository repository, Clock clock) {
        this.repository = repository;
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

    private Gate load() {
        Row r = repository.row();
        OffsetDateTime now = OffsetDateTime.now(clock);
        boolean window = r.from() != null && !now.isBefore(r.from()) && now.isBefore(r.to());
        return new Gate(r.enabled() || window, r.message(), window && !r.enabled() ? r.to() : null);
    }

    @Transactional(readOnly = true)
    public State state() {
        Row r = repository.row();
        OffsetDateTime now = OffsetDateTime.now(clock);
        boolean window = r.from() != null && !now.isBefore(r.from()) && now.isBefore(r.to());
        List<JournalEntry> journal = repository.journal();
        return new State(r.enabled(), window, r.enabled() || window, r.message(),
                r.from() == null ? null : new Window(r.from().toString(), r.to().toString(), r.reason()),
                r.updatedAt().toString(), r.updatedBy(), journal);
    }

    /** Switches maintenance and writes the audit event in the same transaction. */
    @Transactional
    public State setMode(Jwt actor, boolean enabled, String message) {
        String m = message == null || message.isBlank() ? null : message.strip();
        if (m != null && m.length() > 300) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_message", "Message is too long");
        repository.setMode(actor.getSubject(), enabled, m);
        invalidate();
        repository.audit(actor, "settings.maintenance." + (enabled ? "enable" : "disable"));
        return state();
    }

    @Transactional
    public State setWindow(Jwt actor, OffsetDateTime from, OffsetDateTime to, String reason) {
        if (from == null || to == null || !to.isAfter(from) || Duration.between(from, to).toHours() > 24) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_window", "The window must end after it starts and last at most 24 hours");
        }
        if (!to.isAfter(OffsetDateTime.now(clock))) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_window", "The window is already over");
        if (reason == null || !reason.matches("planned_update|database|infrastructure|other")) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_reason", "Unknown maintenance reason");
        }
        repository.setWindow(actor.getSubject(), from, to, reason);
        invalidate();
        repository.audit(actor, "settings.maintenance.schedule");
        return state();
    }

    @Transactional
    public State clearWindow(Jwt actor) {
        repository.clearWindow(actor.getSubject());
        invalidate();
        repository.audit(actor, "settings.maintenance.unschedule");
        return state();
    }
}
