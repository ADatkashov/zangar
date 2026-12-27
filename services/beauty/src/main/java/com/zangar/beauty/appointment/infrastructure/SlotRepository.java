package com.zangar.beauty.appointment.infrastructure;

import com.zangar.beauty.appointment.domain.ServiceContext;
import com.zangar.beauty.appointment.domain.SpecialistCandidate;
import com.zangar.beauty.appointment.domain.WorkingWindow;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Reads behind slot availability. */
@Repository
public class SlotRepository {
    private static final String LIVE_STATUSES = "'pending','confirmed','assigned','accepted','in_progress'";

    private final JdbcClient jdbc;

    SlotRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Optional<ServiceContext> findBookableService(UUID serviceId) {
        return jdbc.sql("""
                        SELECT o.id, o.partner_id, p.name AS partner_name, o.city, p.timezone,
                               o.title_ru, o.title_kk, o.title_en, o.price_type, o.price_from_tenge, o.currency,
                               o.duration_minutes, o.buffer_minutes
                        FROM service_offer o
                        JOIN partner p ON p.id = o.partner_id
                        LEFT JOIN service_category c ON c.id = o.category_id
                        WHERE o.id = :id AND o.active AND p.active AND (o.category_id IS NULL OR c.active)
                        """)
                .param("id", serviceId)
                .query((rs, i) -> new ServiceContext(
                        rs.getObject("id", UUID.class),
                        rs.getObject("partner_id", UUID.class),
                        rs.getString("partner_name"),
                        rs.getString("city"),
                        rs.getString("timezone"),
                        rs.getString("title_ru"),
                        rs.getString("title_kk"),
                        rs.getString("title_en"),
                        rs.getString("price_type"),
                        rs.getInt("price_from_tenge"),
                        rs.getString("currency").trim(),
                        rs.getInt("duration_minutes"),
                        rs.getInt("buffer_minutes")))
                .optional();
    }

    public Optional<SpecialistCandidate> findSpecialist(UUID partnerId, UUID specialistId) {
        return jdbc.sql(
                        "SELECT id, name, active, available FROM specialist WHERE id = :id AND partner_id = :partner")
                .param("id", specialistId)
                .param("partner", partnerId)
                .query((rs, i) -> new SpecialistCandidate(
                        rs.getObject("id", UUID.class), rs.getString("name"), rs.getBoolean("active"), rs.getBoolean("available")))
                .optional();
    }

    public List<UUID> availableSpecialistIds(UUID partnerId) {
        return jdbc.sql("SELECT id FROM specialist WHERE partner_id = :partner AND active AND available ORDER BY name, id")
                .param("partner", partnerId)
                .query(UUID.class)
                .list();
    }

    public Optional<WorkingWindow> window(UUID partnerId, int weekday) {
        return jdbc.sql("SELECT start_time, end_time FROM partner_schedule WHERE partner_id = :partner AND weekday = :weekday")
                .param("partner", partnerId)
                .param("weekday", weekday)
                .query((rs, i) -> new WorkingWindow(rs.getTime("start_time").toLocalTime(), rs.getTime("end_time").toLocalTime()))
                .optional();
    }

    public long overlappingAppointments(UUID partnerId, Instant start, Instant end, UUID excludeAppointmentId) {
        return jdbc.sql("""
                        SELECT count(*) FROM appointment_request
                        WHERE partner_id = :partner AND status IN (%s)
                          AND (CAST(:exclude AS uuid) IS NULL OR id <> :exclude)
                          AND slot_start < :end AND :start < slot_end
                        """.formatted(LIVE_STATUSES))
                .param("partner", partnerId)
                .param("exclude", excludeAppointmentId)
                .param("start", start.atOffset(ZoneOffset.UTC))
                .param("end", end.atOffset(ZoneOffset.UTC))
                .query(Long.class)
                .single();
    }

    public boolean specialistBusy(UUID specialistId, Instant start, Instant end, UUID excludeAppointmentId) {
        return jdbc.sql("""
                        SELECT EXISTS (
                          SELECT 1 FROM appointment_request
                          WHERE specialist_id = :specialist
                            AND (CAST(:exclude AS uuid) IS NULL OR id <> :exclude)
                            AND status IN (%s)
                            AND slot_start < :end AND :start < slot_end)
                        """.formatted(LIVE_STATUSES))
                .param("specialist", specialistId)
                .param("exclude", excludeAppointmentId)
                .param("start", start.atOffset(ZoneOffset.UTC))
                .param("end", end.atOffset(ZoneOffset.UTC))
                .query(Boolean.class)
                .single();
    }

    public boolean timeOffOverlaps(UUID specialistId, Instant start, Instant end) {
        return jdbc.sql("""
                        SELECT EXISTS (
                          SELECT 1 FROM specialist_time_off
                          WHERE specialist_id = :specialist AND starts_at < :end AND :start < ends_at)
                        """)
                .param("specialist", specialistId)
                .param("start", start.atOffset(ZoneOffset.UTC))
                .param("end", end.atOffset(ZoneOffset.UTC))
                .query(Boolean.class)
                .single();
    }
}
