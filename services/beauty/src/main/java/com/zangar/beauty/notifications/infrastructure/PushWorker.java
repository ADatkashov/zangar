package com.zangar.beauty.notifications.infrastructure;

import org.springframework.beans.factory.annotation.Autowired;
import com.zangar.beauty.shared.GlobalEvents;
import com.zangar.beauty.shared.GlobalReplicator;
import com.zangar.beauty.shared.PushRestrictions;
import com.zangar.beauty.shared.Shards;
import com.zangar.beauty.notifications.domain.PushProvider;
import io.micrometer.core.instrument.MeterRegistry;
import jakarta.annotation.PostConstruct;
import jakarta.annotation.PreDestroy;
import java.util.HashMap;
import java.util.UUID;
import java.util.concurrent.Executors;
import java.util.concurrent.ThreadLocalRandom;
import java.util.concurrent.TimeUnit;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/** A single bounded sender. No transaction spans network I/O. Exists only with notifications.push.enabled=true. */
@Component
@ConditionalOnProperty(name = "notifications.push.enabled", havingValue = "true")
public final class PushWorker {
    private final JdbcClient db;
    private final PushProvider provider;
    private final MeterRegistry metrics;
    private final java.util.concurrent.ScheduledExecutorService executor =
            Executors.newSingleThreadScheduledExecutor(Thread.ofPlatform().daemon().name("beauty-push").factory());

    /** A push that failed this often, or is older than the outbox lifetime, is marked dead. */
    private static final int MAX_ATTEMPTS = 7;
    private static final int OUTBOX_TTL_HOURS = 24;

    private final Shards shards;
    private final GlobalReplicator replicator;

    /** One database: no shard to choose. */
    public PushWorker(JdbcClient db, PushProvider provider, MeterRegistry metrics) {
        this(db, provider, metrics, null, null);
    }

    @Autowired
    public PushWorker(JdbcClient db, PushProvider provider, MeterRegistry metrics, Shards shards,
                      GlobalReplicator replicator) {
        this.shards = shards;
        this.replicator = replicator;
        this.db = db;
        this.provider = provider;
        this.metrics = metrics;
    }

    /** Set only while the global data channel is on (ADR-025). */
    private PushRestrictions restrictions;
    private GlobalEvents global;
    private TransactionTemplate transaction;

    @Autowired(required = false)
    void useGlobalData(PushRestrictions received, GlobalEvents events, PlatformTransactionManager transactions) {
        this.restrictions = received;
        this.global = events;
        this.transaction = new TransactionTemplate(transactions);
    }

    @PostConstruct
    void start() {
        executor.scheduleWithFixedDelay(this::cycle, 5, 15, TimeUnit.SECONDS);
    }

    /** One pass over every shard. A shard that fails is counted and does not stop the others. */
    public void cycle() {
        if (shards == null) {
            try {
                deliverDue();
            } catch (RuntimeException ignored) {
                failed();
            }
            return;
        }
        shards.everyShard(() -> {
            if (shards.several()) {
                // Without a current copy of the devices and preferences, this shard sends nothing.
                replicator.replicate(shards.current());
            }
            deliverDue();
        }, e -> failed());
    }

    private void failed() {
        metrics.counter("notifications.worker.errors").increment();
    }

    private void deliverDue() {
        reminders();
        db.sql("""
            UPDATE notification_outbox SET status='dead', updated_at=now()
            WHERE status IN ('queued','sending') AND due_at<=now() AND city_open(city_id)
            AND (attempts>=:maxAttempts OR created_at<now()-:ttlHours*interval '1 hour')
            """).param("maxAttempts", MAX_ATTEMPTS).param("ttlHours", OUTBOX_TTL_HOURS).update();
        for (int i = 0; i < 10 && !Thread.currentThread().isInterrupted() && deliverOne(); i++) {
            // Claim only as capacity becomes available.
        }
    }

    @PreDestroy
    void stop() { executor.shutdownNow(); }

    /** Reminders one hour before the visit: the client (reminder) and the assigned specialist (work_due). */
    void reminders() {
        db.sql("""
            INSERT INTO notification_outbox(event_key,action,appointment_id,device_id,subject,app)
            SELECT 'reminder:'||a.id||':'||extract(epoch from a.slot_start), 'reminder', a.id, d.id, d.subject, d.app
            FROM appointment_request a JOIN notification_device d ON d.subject=a.consumer_subject AND d.app='client'
            WHERE city_open(a.city_id) AND a.status IN ('confirmed','assigned','accepted') AND a.slot_start BETWEEN now() AND now()+interval '1 hour'
            UNION ALL
            SELECT 'work:'||a.id||':'||extract(epoch from a.slot_start), 'work_due', a.id, d.id, d.subject, d.app
            FROM appointment_request a JOIN specialist s ON s.id=a.specialist_id AND s.active AND NOT s.restricted
            JOIN notification_device d ON d.subject=s.subject AND d.app='pro'
            WHERE city_open(a.city_id) AND a.status IN ('assigned','accepted') AND a.slot_start BETWEEN now() AND now()+interval '1 hour'
            ON CONFLICT DO NOTHING
            """).update();
    }

    static long retrySeconds(int attempt) {
        long base = 60L << (attempt - 1);
        return base + ThreadLocalRandom.current().nextLong(base / 2);
    }

    private record Claim(UUID id, int attempt) {}
    private record Recipient(UUID id, String token, String locale, String app, String action, String event, String appointment,
                             String subject, UUID installation) {}

    /** device_id has no foreign key (ADR-024): a delivery queued while its device was being removed is deleted. */
    private boolean discardOrphan(UUID id) {
        return db.sql("""
                DELETE FROM notification_outbox o WHERE o.id=:id
                  AND NOT EXISTS (SELECT 1 FROM notification_device d WHERE d.id=o.device_id)
                """).param("id", id).update() == 1;
    }

    /** Authorization is re-evaluated at send time: a removed member or a reassigned appointment gets nothing. */
    private Recipient authorizedRecipient(UUID id) {
        return db.sql("""
            SELECT d.id,d.token,d.locale,d.app,o.action,o.event_key,o.appointment_id,d.subject,d.installation_id
            FROM notification_outbox o
            JOIN notification_device d ON d.id=o.device_id AND d.subject=o.subject AND d.app=o.app
            JOIN appointment_request a ON a.id=o.appointment_id
            LEFT JOIN notification_preference p ON p.subject=d.subject AND p.app=d.app
            WHERE o.id=:id AND coalesce(p.push_enabled,true)
              AND ((d.app='client' AND a.consumer_subject=d.subject
                    AND (o.action<>'decline' OR a.status='declined'))
                OR (d.app='business' AND EXISTS (SELECT FROM partner_member m
                      WHERE m.subject=d.subject AND m.partner_id=a.partner_id))
                OR (d.app='pro' AND EXISTS (SELECT FROM specialist s
                      WHERE s.subject=d.subject AND s.id=a.specialist_id AND s.active AND NOT s.restricted)))
              AND (o.action NOT IN ('reminder','work_due') OR (a.slot_start>now()
                   AND a.status IN ('confirmed','assigned','accepted')
                   AND o.event_key IN ('reminder:'||a.id||':'||extract(epoch from a.slot_start),
                                       'work:'||a.id||':'||extract(epoch from a.slot_start))))
            """).param("id", id).query((r, i) -> new Recipient(r.getObject(1, UUID.class), r.getString(2),
                    r.getString(3), r.getString(4), r.getString(5), r.getString(6), r.getString(7), r.getString(8),
                    r.getObject(9, UUID.class)))
                .optional().orElse(null);
    }

    private static int removeDevice(JdbcClient database, Recipient recipient) {
        return database.sql("DELETE FROM notification_device WHERE id=:id AND token=:token")
                .param("id", recipient.id).param("token", recipient.token).update();
    }

    /** Removes a registration the provider no longer accepts, and reports the removal with it when the channel is on. */
    private void forget(Recipient recipient) {
        boolean several = shards != null && shards.several();
        if (global == null) {
            removeDevice(db, recipient);
            if (several) {
                // This was a copy: without removing the original it would come back.
                removeDevice(shards.global(), recipient);
            }
            return;
        }
        if (several) {
            removeDevice(db, recipient);
        }
        Runnable original = () -> transaction.executeWithoutResult(tx -> {
            if (removeDevice(db, recipient) == 1) {
                global.deviceChanged(recipient.app, recipient.installation);
            }
        });
        if (several) {
            shards.onPrimary(() -> {
                original.run();
                return null;
            });
        } else {
            original.run();
        }
    }

    public boolean deliverOne() {
        Claim claim = db.sql("""
            UPDATE notification_outbox SET status='sending', attempts=attempts+1,
              due_at=now()+interval '5 minutes', updated_at=now()
            WHERE id=(SELECT id FROM notification_outbox WHERE status IN ('queued','sending')
              AND city_open(city_id) AND due_at<=now() AND attempts<:maxAttempts AND created_at>=now()-:ttlHours*interval '1 hour'
              ORDER BY due_at LIMIT 1 FOR UPDATE SKIP LOCKED)
            RETURNING id,attempts""").param("maxAttempts", MAX_ATTEMPTS).param("ttlHours", OUTBOX_TTL_HOURS)
                .query((r, i) -> new Claim(r.getObject(1, UUID.class), r.getInt(2))).optional().orElse(null);
        if (claim == null) return false;
        Recipient recipient = authorizedRecipient(claim.id);
        String status = "suppressed";
        if (recipient == null && discardOrphan(claim.id)) return true;
        if (recipient != null && restrictions != null
                && restrictions.blocks(recipient.subject, recipient.app, recipient.id)) {
            recipient = null;
        }
        if (recipient != null) {
            var data = new HashMap<String, String>();
            data.put("app", recipient.app);
            data.put("domain", "beauty");
            data.put("action", recipient.action);
            data.put("eventId", "beauty:" + recipient.event.replaceFirst("^appointment_event:", ""));
            data.put("targetId", recipient.appointment);
            var result = provider.send(recipient.token, recipient.locale, data);
            metrics.counter("notifications.push", "result", result.name(), "app", recipient.app).increment();
            status = switch (result) {
                case SENT -> "accepted";
                case FAILED -> "dead";
                case RETRY -> claim.attempt == MAX_ATTEMPTS ? "dead" : "queued";
                case INVALID -> {
                    // A concurrent refresh must never revoke a fresh token.
                    forget(recipient);
                    yield "suppressed";
                }
            };
        }
        db.sql("""
            UPDATE notification_outbox SET status=:status,updated_at=now(),due_at=now()+:delay*interval '1 second'
            WHERE id=:id AND status='sending' AND attempts=:attempt
            """).param("status", status).param("delay", retrySeconds(claim.attempt))
                .param("id", claim.id).param("attempt", claim.attempt).update();
        return true;
    }
}
