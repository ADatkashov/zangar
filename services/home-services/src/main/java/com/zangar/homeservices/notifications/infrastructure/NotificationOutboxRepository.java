package com.zangar.homeservices.notifications.infrastructure;

import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The push outbox: event generation, claiming and the delivery-time re-check. */
@Repository
public class NotificationOutboxRepository {
    public record Claim(UUID id, int attempt) {}
    public record Recipient(UUID id, String token, String locale, String app, String action,
                             String subject, String event, String booking, String target, String orderNumber, String service,
                             java.time.OffsetDateTime slot, String status, boolean hideDetails,
                             boolean orders, boolean reminders, boolean support) {}

    private final JdbcClient db;

    public NotificationOutboxRepository(JdbcClient db) {
        this.db = db;
    }

    /**
     * Time-based events. Each row is keyed by the thing it is about plus the time it is about, so it is created once per
     * (device, order, slot) and never repeats; the delivery query re-checks the condition at send time.
     */
    public void insertReminders() {
        db.sql("""
            INSERT INTO notification_outbox(event_key,action,booking_id,target_id,device_id,subject,app)
            SELECT 'decision:'||b.id||':'||extract(epoch from b.decision_deadline_at),
                   'decision_due',b.id,NULL::uuid,d.id,d.subject,d.app
            FROM booking_request b JOIN partner_member m ON b.partner_id=m.partner_id
            JOIN notification_device d ON d.subject=m.subject AND d.app='business'
            WHERE city_open(b.city_id) AND b.status='pending' AND b.decision_deadline_at BETWEEN now() AND now()+interval '5 minutes'
            UNION ALL
            SELECT 'work:'||b.id||':'||extract(epoch from b.slot_start),
                   'work_due',b.id,NULL::uuid,d.id,d.subject,d.app
            FROM booking_request b JOIN specialist s ON s.id=b.specialist_id AND s.active AND NOT s.restricted
            JOIN notification_device d ON d.subject=s.subject AND d.app='pro'
            WHERE city_open(b.city_id) AND b.status IN ('assigned','accepted') AND b.slot_start BETWEEN now() AND now()+interval '1 hour'
            UNION ALL
            SELECT 'visit:'||b.id||':'||extract(epoch from b.slot_start),
                   'visit_due',b.id,NULL::uuid,d.id,d.subject,d.app
            FROM booking_request b JOIN notification_device d ON d.subject=b.consumer_subject AND d.app='client'
            WHERE city_open(b.city_id) AND b.status IN ('confirmed','assigned','accepted') AND b.slot_start BETWEEN now() AND now()+interval '2 hours'
            UNION ALL
            -- Business: confirmed, still no specialist 30 minutes after the confirmation.
            SELECT 'assign:'||b.id||':'||extract(epoch from b.slot_start),
                   'assign_due',b.id,NULL::uuid,d.id,d.subject,d.app
            FROM booking_request b JOIN partner_member m ON m.partner_id=b.partner_id
            JOIN notification_device d ON d.subject=m.subject AND d.app='business'
            WHERE city_open(b.city_id) AND b.status='confirmed' AND b.specialist_id IS NULL AND b.slot_start>now()
              AND EXISTS (SELECT 1 FROM booking_event e WHERE e.booking_id=b.id AND e.action='confirm'
                          AND e.created_at<now()-interval '30 minutes')
            UNION ALL
            -- Control SLA 1: a confirmed order with no specialist, visit within 2 hours.
            SELECT 'sla-unassigned:'||b.id||':'||extract(epoch from b.slot_start),
                   'sla_unassigned',b.id,NULL::uuid,d.id,d.subject,d.app
            FROM booking_request b CROSS JOIN notification_device d
            WHERE city_open(b.city_id) AND d.app='control' AND b.status='confirmed' AND b.specialist_id IS NULL
              AND b.slot_start BETWEEN now() AND now()+interval '2 hours'
            UNION ALL
            -- Control SLA 2: a dispute open for 24 hours with no reply from Control.
            SELECT 'sla-dispute:'||x.id,'sla_dispute',x.booking_id,x.id,d.id,d.subject,d.app
            FROM dispute x CROSS JOIN notification_device d
            WHERE city_open(x.city_id) AND d.app='control' AND x.status='open' AND x.created_at<now()-interval '24 hours'
              AND NOT EXISTS (SELECT 1 FROM dispute_message m WHERE m.dispute_id=x.id AND m.author_role='control')
            ON CONFLICT DO NOTHING
            """).update();
    }

    public record Backlog(long pending, double oldestSeconds, long stuck) {}

    public Backlog backlog() {
        return db.sql("""
            SELECT count(*), greatest(0, extract(epoch FROM now()-min(created_at))),
                   count(*) FILTER (WHERE status='sending' AND due_at<=now())
            FROM notification_outbox WHERE status IN ('queued','sending')
            """).query((r,i) -> new Backlog(r.getLong(1), r.getDouble(2), r.getLong(3))).single();
    }

    public void expire() {
        db.sql("""
            UPDATE notification_outbox SET status='dead', updated_at=now()
            WHERE status IN ('queued','sending') AND due_at<=now() AND city_open(city_id)
            AND (attempts>=7 OR created_at<now()-interval '24 hours')
            """).update();
    }

    public Optional<Claim> claim() {
        return db.sql("""
            UPDATE notification_outbox SET status='sending', attempts=attempts+1,
              due_at=now()+interval '5 minutes', updated_at=now()
            WHERE id=(SELECT id FROM notification_outbox WHERE status IN ('queued','sending')
              AND city_open(city_id) AND due_at<=now() AND attempts<7 AND created_at>=now()-interval '24 hours'
              ORDER BY due_at LIMIT 1 FOR UPDATE SKIP LOCKED)
            RETURNING id,attempts
            """).query((r,i) -> new Claim(r.getObject(1,UUID.class),r.getInt(2))).optional();
    }

    /** Empty when the event must no longer be sent. */
    public Optional<Recipient> recipient(UUID claimId) {
        return db.sql("""
            SELECT d.id,d.token,d.locale,d.app,o.action,d.subject,o.event_key,o.booking_id,o.target_id,
                   b.order_number,
                   CASE d.locale WHEN 'kk' THEN coalesce(so.title_kk,so.title) WHEN 'en' THEN coalesce(so.title_en,so.title) ELSE so.title END,
                   b.slot_start,b.status,coalesce(p.hide_details,false) OR NOT home_notification_allowed(d.subject, d.app, 'details'),
                   coalesce(p.orders_enabled,true) AND home_notification_allowed(d.subject, d.app, 'orders'),coalesce(p.reminders_enabled,true) AND home_notification_allowed(d.subject, d.app, 'reminders'),coalesce(p.support_enabled,true) AND home_notification_allowed(d.subject, d.app, 'support')
            FROM notification_outbox o
            JOIN notification_device d ON d.id=o.device_id AND d.subject=o.subject AND d.app=o.app
            LEFT JOIN notification_preference p ON p.subject=d.subject AND p.app=d.app
            LEFT JOIN booking_request b ON b.id=o.booking_id
            LEFT JOIN service_offer so ON so.id=b.offer_id
            WHERE o.id=:id AND coalesce(p.push_enabled,true) AND home_notification_allowed(d.subject, d.app, 'push')
              AND (o.booking_id IS NULL OR d.app='control'
                OR (d.app='client' AND b.consumer_subject=d.subject)
                OR (d.app='business' AND EXISTS (SELECT FROM partner_member m
                      WHERE m.subject=d.subject AND m.partner_id=b.partner_id
                        AND (m.role<>'STAFF' OR m.specialist_id=b.specialist_id)))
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
            """).param("id",claimId).query((r,i) -> new Recipient(r.getObject(1,UUID.class),r.getString(2),
                    r.getString(3),r.getString(4),r.getString(5),r.getString(6),r.getString(7),r.getString(8),
                    r.getString(9),r.getString(10),r.getString(11),r.getObject(12,java.time.OffsetDateTime.class),
                    r.getString(13),r.getBoolean(14),r.getBoolean(15),r.getBoolean(16),r.getBoolean(17)))
                .optional();
    }

    /**
     * {@code device_id} has no foreign key (ADR-024): a delivery queued while its device was being removed is deleted,
     * not kept with the person's subject. True when such a row was removed.
     */
    public boolean discardOrphan(UUID claimId) {
        return db.sql("DELETE FROM notification_outbox o WHERE o.id=:id "
                        + "AND NOT EXISTS (SELECT 1 FROM notification_device d WHERE d.id=o.device_id)")
                .param("id",claimId).update() == 1;
    }

    /** A concurrent refresh must never revoke a fresh token. */
    public void deleteDevice(UUID deviceId, String token) {
        // A read copy of another shard cannot revoke it; the primary does when its own delivery fails.
        db.sql("DELETE FROM notification_device WHERE id=:id AND token=:token AND NOT home_is_read_copy()")
                .param("id",deviceId).param("token",token).update();
    }

    public void finish(Claim claim, String status, long delaySeconds) {
        db.sql("""
            UPDATE notification_outbox SET status=:status,updated_at=now(),due_at=now()+:delay*interval '1 second'
            WHERE id=:id AND status='sending' AND attempts=:attempt
            """).param("status",status).param("delay",delaySeconds)
                .param("id",claim.id()).param("attempt",claim.attempt()).update();
    }
}
