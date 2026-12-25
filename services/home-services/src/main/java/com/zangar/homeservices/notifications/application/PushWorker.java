package com.zangar.homeservices.notifications.application;

import com.zangar.homeservices.notifications.domain.PushProvider;
import com.zangar.homeservices.notifications.domain.PushTemplates;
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

/** A single bounded sender, independent of the booking deadline scheduler. No transaction spans I/O. */
@Component
@ConditionalOnProperty(name = "notifications.push.enabled", havingValue = "true")
public final class PushWorker {
    private final JdbcClient db;
    private final PushProvider provider;
    private final MeterRegistry metrics;
    private final java.util.concurrent.ScheduledExecutorService executor =
            Executors.newSingleThreadScheduledExecutor(Thread.ofPlatform().daemon().name("home-push").factory());

    public PushWorker(JdbcClient db, PushProvider provider, MeterRegistry metrics) {
        this.db = db;
        this.provider = provider;
        this.metrics = metrics;
    }

    @PostConstruct
    void start() {
        executor.scheduleWithFixedDelay(() -> {
            try {
                reminders();
                db.sql("""
                    UPDATE notification_outbox SET status='dead', updated_at=now()
                    WHERE status IN ('queued','sending') AND due_at<=now()
                    AND (attempts>=7 OR created_at<now()-interval '24 hours')
                    """).update();
                for (int i = 0; i < 10 && !Thread.currentThread().isInterrupted() && deliverOne(); i++) {
                    // Claim only as capacity becomes available.
                }
            } catch (RuntimeException ignored) {
                metrics.counter("notifications.worker.errors").increment();
            }
        }, 5, 15, TimeUnit.SECONDS);
    }

    @PreDestroy
    void stop() { executor.shutdownNow(); }

    /**
     * Time-based events. Each row is keyed by the thing it is about plus the time it is about, so it is created once per
     * (device, order, slot) and never repeats; the delivery query re-checks the condition at send time.
     */
    public void reminders() {
        db.sql("""
            INSERT INTO notification_outbox(event_key,action,booking_id,target_id,device_id,subject,app)
            SELECT 'decision:'||b.id||':'||extract(epoch from b.decision_deadline_at),
                   'decision_due',b.id,NULL::uuid,d.id,d.subject,d.app
            FROM booking_request b JOIN partner_member m ON b.partner_id=m.partner_id
            JOIN notification_device d ON d.subject=m.subject AND d.app='business'
            WHERE b.status='pending' AND b.decision_deadline_at BETWEEN now() AND now()+interval '5 minutes'
            UNION ALL
            SELECT 'work:'||b.id||':'||extract(epoch from b.slot_start),
                   'work_due',b.id,NULL::uuid,d.id,d.subject,d.app
            FROM booking_request b JOIN specialist s ON s.id=b.specialist_id AND s.active AND NOT s.restricted
            JOIN notification_device d ON d.subject=s.subject AND d.app='pro'
            WHERE b.status IN ('assigned','accepted') AND b.slot_start BETWEEN now() AND now()+interval '1 hour'
            UNION ALL
            SELECT 'visit:'||b.id||':'||extract(epoch from b.slot_start),
                   'visit_due',b.id,NULL::uuid,d.id,d.subject,d.app
            FROM booking_request b JOIN notification_device d ON d.subject=b.consumer_subject AND d.app='client'
            WHERE b.status IN ('confirmed','assigned','accepted') AND b.slot_start BETWEEN now() AND now()+interval '2 hours'
            UNION ALL
            -- Business: confirmed, still no specialist 30 minutes after the confirmation.
            SELECT 'assign:'||b.id||':'||extract(epoch from b.slot_start),
                   'assign_due',b.id,NULL::uuid,d.id,d.subject,d.app
            FROM booking_request b JOIN partner_member m ON m.partner_id=b.partner_id
            JOIN notification_device d ON d.subject=m.subject AND d.app='business'
            WHERE b.status='confirmed' AND b.specialist_id IS NULL AND b.slot_start>now()
              AND EXISTS (SELECT 1 FROM booking_event e WHERE e.booking_id=b.id AND e.action='confirm'
                          AND e.created_at<now()-interval '30 minutes')
            UNION ALL
            -- Control SLA 1: a confirmed order with no specialist, visit within 2 hours.
            SELECT 'sla-unassigned:'||b.id||':'||extract(epoch from b.slot_start),
                   'sla_unassigned',b.id,NULL::uuid,d.id,d.subject,d.app
            FROM booking_request b CROSS JOIN notification_device d
            WHERE d.app='control' AND b.status='confirmed' AND b.specialist_id IS NULL
              AND b.slot_start BETWEEN now() AND now()+interval '2 hours'
            UNION ALL
            -- Control SLA 2: a dispute open for 24 hours with no reply from Control.
            SELECT 'sla-dispute:'||x.id,'sla_dispute',x.booking_id,x.id,d.id,d.subject,d.app
            FROM dispute x CROSS JOIN notification_device d
            WHERE d.app='control' AND x.status='open' AND x.created_at<now()-interval '24 hours'
              AND NOT EXISTS (SELECT 1 FROM dispute_message m WHERE m.dispute_id=x.id AND m.author_role='control')
            ON CONFLICT DO NOTHING
            """).update();
    }

    static long retrySeconds(int attempt) {
        long base = 60L << (attempt - 1);
        return base + ThreadLocalRandom.current().nextLong(base / 2);
    }

    private record Claim(UUID id, int attempt) {}
    private record Recipient(UUID id, String token, String locale, String app, String action,
                             String event, String booking, String target, String orderNumber, String service,
                             java.time.OffsetDateTime slot, String status, boolean hideDetails,
                             boolean orders, boolean reminders, boolean support) {}

    public boolean deliverOne() {
        Claim claim = db.sql("""
            UPDATE notification_outbox SET status='sending', attempts=attempts+1,
              due_at=now()+interval '5 minutes', updated_at=now()
            WHERE id=(SELECT id FROM notification_outbox WHERE status IN ('queued','sending')
              AND due_at<=now() AND attempts<7 AND created_at>=now()-interval '24 hours'
              ORDER BY due_at LIMIT 1 FOR UPDATE SKIP LOCKED)
            RETURNING id,attempts
            """).query((r,i) -> new Claim(r.getObject(1,UUID.class),r.getInt(2))).optional().orElse(null);
        if (claim == null) return false;
        Recipient recipient = db.sql("""
            SELECT d.id,d.token,d.locale,d.app,o.action,o.event_key,o.booking_id,o.target_id,
                   b.order_number,
                   CASE d.locale WHEN 'kk' THEN coalesce(so.title_kk,so.title) WHEN 'en' THEN coalesce(so.title_en,so.title) ELSE so.title END,
                   b.slot_start,b.status,coalesce(p.hide_details,false),
                   coalesce(p.orders_enabled,true),coalesce(p.reminders_enabled,true),coalesce(p.support_enabled,true)
            FROM notification_outbox o
            JOIN notification_device d ON d.id=o.device_id AND d.subject=o.subject AND d.app=o.app
            LEFT JOIN notification_preference p ON p.subject=d.subject AND p.app=d.app
            LEFT JOIN booking_request b ON b.id=o.booking_id
            LEFT JOIN service_offer so ON so.id=b.offer_id
            WHERE o.id=:id AND coalesce(p.push_enabled,true)
              AND (o.booking_id IS NULL OR d.app='control'
                OR (d.app='client' AND b.consumer_subject=d.subject)
                OR (d.app='business' AND EXISTS (SELECT FROM partner_member m
                      WHERE m.subject=d.subject AND m.partner_id=b.partner_id))
                OR (d.app='pro' AND EXISTS (SELECT FROM specialist s
                      WHERE s.subject=d.subject AND s.id=b.specialist_id AND s.active AND NOT s.restricted))
                OR (o.action='unassign' AND d.app='pro' AND EXISTS (SELECT FROM specialist s
                      WHERE s.subject=d.subject AND s.id=o.target_id AND s.active AND NOT s.restricted)))
              AND (o.action<>'unassign' OR b.specialist_id IS DISTINCT FROM o.target_id)
              AND (o.action<>'assign_due' OR (b.status='confirmed' AND b.specialist_id IS NULL AND b.slot_start>now()
                   AND o.event_key='assign:'||b.id||':'||extract(epoch from b.slot_start)))
              AND (o.action<>'sla_unassigned' OR (b.status='confirmed' AND b.specialist_id IS NULL AND b.slot_start>now()
                   AND o.event_key='sla-unassigned:'||b.id||':'||extract(epoch from b.slot_start)))
              AND (o.action<>'sla_dispute' OR EXISTS (SELECT FROM dispute x WHERE x.id=o.target_id AND x.status='open'
                   AND NOT EXISTS (SELECT FROM dispute_message m WHERE m.dispute_id=x.id AND m.author_role='control')))
              AND (o.action<>'decision_due' OR (b.status='pending' AND b.decision_deadline_at>now()
                   AND o.event_key='decision:'||b.id||':'||extract(epoch from b.decision_deadline_at)))
              AND (o.action<>'visit_due' OR (b.status IN ('confirmed','assigned','accepted') AND b.slot_start>now()
                   AND o.event_key='visit:'||b.id||':'||extract(epoch from b.slot_start)))
              AND (o.action<>'work_due' OR (b.status IN ('assigned','accepted') AND b.slot_start>now()
                   AND o.event_key='work:'||b.id||':'||extract(epoch from b.slot_start)))
            """).param("id",claim.id).query((r,i) -> new Recipient(r.getObject(1,UUID.class),r.getString(2),
                    r.getString(3),r.getString(4),r.getString(5),r.getString(6),r.getString(7),r.getString(8),
                    r.getString(9),r.getString(10),r.getObject(11,java.time.OffsetDateTime.class),r.getString(12),
                    r.getBoolean(13),r.getBoolean(14),r.getBoolean(15),r.getBoolean(16)))
                .optional().orElse(null);
        String status = "suppressed";
        if (recipient != null && PushTemplates.silent(PushTemplates.HOME,recipient.app,recipient.action)) {
            recipient = null; // internal step, never shown to this audience
        }
        if (recipient != null) {
            var data = new HashMap<String,String>();
            data.put("app",recipient.app);
            data.put("domain","home");
            data.put("action",recipient.action);
            data.put("eventId",recipient.event.replaceFirst("^booking_event:", ""));
            if (recipient.booking != null) data.put("bookingId",recipient.booking);
            if (recipient.target != null) data.put("targetId",recipient.target);
            var content = PushTemplates.render(new PushTemplates.Facts(PushTemplates.HOME,recipient.app,recipient.action,
                    recipient.locale,recipient.orderNumber,recipient.service,recipient.slot,recipient.status,
                    recipient.hideDetails,java.time.Instant.now()));
            boolean wanted = switch (PushTemplates.Category.ofChannel(content.category())) {
                case ORDERS -> recipient.orders;
                case REMINDERS -> recipient.reminders;
                case SUPPORT -> recipient.support;
            };
            var result = wanted ? provider.send(recipient.token,content,data) : PushProvider.Result.SUPPRESSED;
            metrics.counter("notifications.push","result",result.name(),"app",recipient.app).increment();
            status = switch (result) {
                case SENT -> "accepted";
                case SUPPRESSED -> "suppressed"; // the user switched this category off
                case FAILED -> "dead";
                case RETRY -> claim.attempt == 7 ? "dead" : "queued";
                case INVALID -> {
                    // A concurrent refresh must never revoke a fresh token.
                    db.sql("DELETE FROM notification_device WHERE id=:id AND token=:token")
                            .param("id",recipient.id).param("token",recipient.token).update();
                    yield "suppressed";
                }
            };
        }
        db.sql("""
            UPDATE notification_outbox SET status=:status,updated_at=now(),due_at=now()+:delay*interval '1 second'
            WHERE id=:id AND status='sending' AND attempts=:attempt
            """).param("status",status).param("delay",retrySeconds(claim.attempt))
                .param("id",claim.id).param("attempt",claim.attempt).update();
        return true;
    }
}
