package com.zangar.homeservices.tracking.infrastructure;

import java.time.Duration;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class LocationRepository {
    public record Point(double latitude, double longitude, Integer accuracyMeters, Instant recordedAt) {}

    private final JdbcClient jdbc;

    LocationRepository(JdbcClient jdbc) { this.jdbc = jdbc; }

    /** Status of the specialist's own order, locked so a concurrent arrival cannot leave a point behind. */
    public Optional<String> lockedStatus(UUID bookingId, UUID specialistId) {
        return jdbc.sql("SELECT status FROM booking_request WHERE id = :id AND specialist_id = :specialist FOR UPDATE")
                .param("id", bookingId).param("specialist", specialistId).query(String.class).optional();
    }

    public void upsert(UUID bookingId, UUID specialistId, double latitude, double longitude, Integer accuracy, Instant at,
                       Duration minInterval) {
        jdbc.sql("""
                INSERT INTO specialist_location AS current (booking_id, specialist_id, latitude, longitude, accuracy_m, recorded_at)
                VALUES (:id, :specialist, :lat, :lon, CAST(:accuracy AS integer), :at)
                ON CONFLICT (booking_id) DO UPDATE SET specialist_id = excluded.specialist_id, latitude = excluded.latitude,
                    longitude = excluded.longitude, accuracy_m = excluded.accuracy_m, recorded_at = excluded.recorded_at
                WHERE current.recorded_at <= excluded.recorded_at - make_interval(secs => :interval)""")
                .param("id", bookingId).param("specialist", specialistId).param("lat", latitude).param("lon", longitude)
                .param("accuracy", accuracy).param("at", OffsetDateTime.ofInstant(at, ZoneOffset.UTC))
                .param("interval", (double) minInterval.toSeconds()).update();
    }

    public void delete(UUID bookingId, UUID specialistId) {
        jdbc.sql("DELETE FROM specialist_location WHERE booking_id = :id AND specialist_id = :specialist")
                .param("id", bookingId).param("specialist", specialistId).update();
    }

    /** Only while the order is still on the way and the point is by its current specialist. */
    public Optional<Point> onTheWay(UUID bookingId, Instant notBefore) {
        return jdbc.sql("""
                SELECT l.latitude, l.longitude, l.accuracy_m, l.recorded_at FROM specialist_location l
                JOIN booking_request b ON b.id = l.booking_id AND b.specialist_id = l.specialist_id AND b.status = 'en_route'
                WHERE l.booking_id = :id AND l.recorded_at >= :since""")
                .param("id", bookingId).param("since", OffsetDateTime.ofInstant(notBefore, ZoneOffset.UTC))
                .query((rs, row) -> new Point(rs.getDouble("latitude"), rs.getDouble("longitude"),
                        rs.getObject("accuracy_m", Integer.class), rs.getObject("recorded_at", OffsetDateTime.class).toInstant()))
                .optional();
    }
}
