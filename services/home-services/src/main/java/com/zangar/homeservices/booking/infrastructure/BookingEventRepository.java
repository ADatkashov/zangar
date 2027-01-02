package com.zangar.homeservices.booking.infrastructure;

import com.zangar.homeservices.booking.application.Dtos.*;
import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.booking.application.OrderQueryDtos.*;
import io.micrometer.core.instrument.MeterRegistry;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Event writes participate in the transaction that changed the booking. */
@Repository
public class BookingEventRepository {
    private final JdbcClient jdbc;

    private final MeterRegistry metrics;

    public BookingEventRepository(JdbcClient jdbc, MeterRegistry metrics) {
        this.metrics = metrics;
        this.jdbc = jdbc;
    }

    /** Actor role of the latest cancellation event per booking, for the rows that were cancelled. */
    java.util.Map<UUID, String> cancelledByOf(java.util.Collection<UUID> bookingIds) {
        if (bookingIds.isEmpty()) return java.util.Map.of();
        var rows = jdbc.sql("""
                        SELECT booking_id, actor_role FROM booking_event
                        WHERE booking_id IN (:ids) AND to_status = 'cancelled' ORDER BY id DESC""")
                .param("ids", bookingIds)
                .query((rs, n) -> new java.util.AbstractMap.SimpleEntry<>(rs.getObject(1, UUID.class), rs.getString(2))).list();
        var byBooking = new java.util.LinkedHashMap<UUID, String>();
        for (var row : rows) byBooking.putIfAbsent(row.getKey(), row.getValue());
        return byBooking;
    }

    /**
     * Partner-visible history: action, from/to status and actor role. Subjects never leave the service; of the event
     * details only what the specialist asked the company for: the wanted time and the problem's reason code.
     */
    public List<PartnerEventView> partnerTimeline(UUID booking) {
        return jdbc.sql("SELECT action, from_status, to_status, actor_role, created_at, reason_code,"
                        + " CASE WHEN action = 'reschedule_requested' THEN detail END, CASE WHEN action = 'problem_reported' THEN detail END FROM booking_event WHERE booking_id = :b ORDER BY id")
                .param("b", booking).query((rs, n) -> new PartnerEventView(rs.getString(1), rs.getString(2), rs.getString(3),
                        rs.getString(4), WireTime.iso(rs.getObject(5, OffsetDateTime.class)), rs.getString(6),
                        rs.getString(7), rs.getString(8))).list();
    }

    public void addEvent(UUID booking, String role, String subject, String action, String from, String to, String detail) {
        jdbc.sql("""
                INSERT INTO booking_event(booking_id, actor_role, actor_subject, action, from_status, to_status, detail)
                VALUES (:b, :r, :s, :a, :f, :t, :d)""")
                .param("b", booking).param("r", role).param("s", subject).param("a", action).param("f", from).param("t", to)
                .param("d", detail).update();
        countCommitted(action);
    }

    /** Audit event carrying a structured reason (business reschedule); `detail` stays the new slot. */
    public void addEvent(UUID booking, String role, String subject, String action, String from, String to, String detail, String reasonCode) {
        jdbc.sql("""
                INSERT INTO booking_event(booking_id, actor_role, actor_subject, action, from_status, to_status, detail, reason_code)
                VALUES (:b, :r, :s, :a, :f, :t, :d, :rc)""")
                .param("b", booking).param("r", role).param("s", subject).param("a", action).param("f", from).param("t", to)
                .param("d", detail).param("rc", reasonCode).update();
        countCommitted(action);
    }

    private void countCommitted(String action) {
        String bucket = switch (action) {
            case "create", "confirm", "accept", "assign", "unassign", "decline",
                    "cancel", "auto_decline", "complete", "reschedule" -> action;
            default -> "other";
        };
        var counter = metrics.counter("zangar.booking.events", "action", bucket);
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override public void afterCommit() { counter.increment(); }
            });
        } else {
            counter.increment();
        }
    }

    public List<TimelineEntry> timeline(UUID booking) {
        return jdbc.sql("SELECT action, to_status, created_at FROM booking_event WHERE booking_id = :b ORDER BY id")
                .param("b", booking).query((rs, n) -> new TimelineEntry(rs.getString(1), rs.getString(2),
                        WireTime.iso(rs.getObject(3, OffsetDateTime.class)))).list();
    }

    public boolean rescheduled(UUID booking) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM booking_event WHERE booking_id = :id AND action = 'reschedule')")
                .param("id", booking).query(Boolean.class).single();
    }

    /** True when the latest completion of the booking was made by the business (idempotent replay of a business completion). */
    public boolean completedByBusiness(UUID booking) {
        return jdbc.sql("SELECT actor_role FROM booking_event WHERE booking_id = :b AND action = 'complete' AND to_status = 'completed' ORDER BY id DESC LIMIT 1")
                .param("b", booking).query(String.class).optional().map("business"::equals).orElse(false);
    }
}
