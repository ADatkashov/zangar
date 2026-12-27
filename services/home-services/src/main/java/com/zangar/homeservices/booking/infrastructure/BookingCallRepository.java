package com.zangar.homeservices.booking.infrastructure;

import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class BookingCallRepository {
    private final JdbcClient jdbc;

    public BookingCallRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public record CallSessionRow(UUID id, UUID bookingId, String status, String provider, OffsetDateTime expiresAt) {}

    /** The newest still-valid call session for this partner+booking, if any (reused instead of spamming new ones). */
    public Optional<CallSessionRow> activeCallSession(UUID partnerId, UUID bookingId, Instant now) {
        return jdbc.sql("""
                        SELECT id, booking_id, status, provider, expires_at FROM booking_call_session
                        WHERE partner_id = :p AND booking_id = :b AND expires_at > :now
                        ORDER BY created_at DESC, id DESC LIMIT 1""")
                .param("p", partnerId).param("b", bookingId).param("now", now.atOffset(java.time.ZoneOffset.UTC))
                .query((rs, n) -> new CallSessionRow(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class),
                        rs.getString(3), rs.getString(4), rs.getObject(5, OffsetDateTime.class))).optional();
    }

    public UUID insertCallSession(UUID bookingId, UUID partnerId, String initiatedBy, String provider, Instant expiresAt) {
        UUID id = UUID.randomUUID();
        jdbc.sql("""
                        INSERT INTO booking_call_session(id, booking_id, partner_id, initiated_by, provider, status, expires_at)
                        VALUES (:id, :b, :p, :by, :pr, 'requested', :exp)""")
                .param("id", id).param("b", bookingId).param("p", partnerId).param("by", initiatedBy)
                .param("pr", provider).param("exp", expiresAt.atOffset(java.time.ZoneOffset.UTC)).update();
        return id;
    }
}
