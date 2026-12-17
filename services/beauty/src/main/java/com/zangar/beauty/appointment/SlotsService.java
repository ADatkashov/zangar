package com.zangar.beauty.appointment;

import com.zangar.beauty.web.ApiException;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Duration/buffer-aware slot generation for one Beauty service.
 * The database exclusion constraints are the final race guard; this service only explains availability.
 */
@Service
public class SlotsService {
    static final int HORIZON_DAYS = 60;
    private static final int GRID_MINUTES = 15;
    private static final String LIVE_STATUSES = "'pending','confirmed','assigned','accepted','in_progress'";

    private final JdbcClient jdbc;
    private final Clock clock;

    public SlotsService(JdbcClient jdbc, Clock clock) {
        this.jdbc = jdbc;
        this.clock = clock;
    }

    public record ServiceContext(
            UUID id,
            UUID partnerId,
            String partnerName,
            String city,
            String timezone,
            String titleRu,
            String titleKk,
            String titleEn,
            String priceType,
            int priceFromTenge,
            String currency,
            int durationMinutes,
            int bufferMinutes) {
        public int occupiedMinutes() { return durationMinutes + bufferMinutes; }
        public ZoneId zone() { return ZoneId.of(timezone); }
    }

    public record SpecialistCandidate(UUID id, String name, boolean active, boolean available) {}

    private record Window(LocalTime start, LocalTime end) {}

    public ServiceContext loadBookableService(UUID serviceId) {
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
                .optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
    }

    public SpecialistCandidate requireSpecialist(UUID partnerId, UUID specialistId) {
        Optional<SpecialistCandidate> found = jdbc.sql(
                        "SELECT id, name, active, available FROM specialist WHERE id = :id AND partner_id = :partner")
                .param("id", specialistId)
                .param("partner", partnerId)
                .query((rs, i) -> new SpecialistCandidate(
                        rs.getObject("id", UUID.class), rs.getString("name"), rs.getBoolean("active"), rs.getBoolean("available")))
                .optional();
        if (found.isEmpty()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "specialist_not_found", "Specialist not found");
        }
        SpecialistCandidate candidate = found.get();
        if (!candidate.active() || !candidate.available()) {
            throw new ApiException(HttpStatus.CONFLICT, "specialist_not_available", "Specialist is not available");
        }
        return candidate;
    }

    List<UUID> candidateSpecialists(ServiceContext service, UUID specialistId) {
        if (specialistId != null) {
            return List.of(requireSpecialist(service.partnerId(), specialistId).id());
        }
        return jdbc.sql("SELECT id FROM specialist WHERE partner_id = :partner AND active AND available ORDER BY name, id")
                .param("partner", service.partnerId())
                .query(UUID.class)
                .list();
    }

    private Optional<Window> window(UUID partnerId, int weekday) {
        return jdbc.sql("SELECT start_time, end_time FROM partner_schedule WHERE partner_id = :partner AND weekday = :weekday")
                .param("partner", partnerId)
                .param("weekday", weekday)
                .query((rs, i) -> new Window(rs.getTime("start_time").toLocalTime(), rs.getTime("end_time").toLocalTime()))
                .optional();
    }

    private List<Instant> grid(ServiceContext service, LocalDate date) {
        Optional<Window> window = window(service.partnerId(), date.getDayOfWeek().getValue());
        if (window.isEmpty()) return List.of();
        List<Instant> starts = new ArrayList<>();
        LocalTime cursor = window.get().start();
        while (!cursor.plusMinutes(service.occupiedMinutes()).isAfter(window.get().end())) {
            starts.add(date.atTime(cursor).atZone(service.zone()).toInstant());
            cursor = cursor.plusMinutes(GRID_MINUTES);
        }
        return starts;
    }

    @Transactional(readOnly = true)
    public List<AppointmentViews.SlotView> slots(UUID serviceId, UUID specialistId, LocalDate date) {
        ServiceContext service = loadBookableService(serviceId);
        List<UUID> candidates = candidateSpecialists(service, specialistId);
        LocalDate today = LocalDate.now(clock.withZone(service.zone()));
        if (date.isBefore(today) || date.isAfter(today.plusDays(HORIZON_DAYS))) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_slot", "The date is outside the booking window");
        }
        Instant now = clock.instant();
        List<AppointmentViews.SlotView> out = new ArrayList<>();
        for (Instant start : grid(service, date)) {
            boolean available = start.isAfter(now) && isAvailable(service, candidates, start, null);
            out.add(new AppointmentViews.SlotView(start.atOffset(ZoneOffset.UTC), available));
        }
        return out;
    }

    public void validateSlot(ServiceContext service, UUID specialistId, OffsetDateTime slotStart, UUID excludeAppointmentId) {
        Instant start = slotStart.toInstant();
        LocalDate day = start.atZone(service.zone()).toLocalDate();
        LocalDate today = LocalDate.now(clock.withZone(service.zone()));
        if (!start.isAfter(clock.instant()) || day.isBefore(today) || day.isAfter(today.plusDays(HORIZON_DAYS))
                || !grid(service, day).contains(start)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_slot", "The slot is not offered by this service");
        }
        List<UUID> candidates = candidateSpecialists(service, specialistId);
        if (!isAvailable(service, candidates, start, excludeAppointmentId)) {
            throw new ApiException(HttpStatus.CONFLICT, "slot_taken", "The slot is no longer available");
        }
    }

    public void assertSpecialistCanTake(UUID partnerId, UUID specialistId, Instant start, int occupiedMinutes, UUID excludeAppointmentId) {
        requireSpecialist(partnerId, specialistId);
        Instant end = start.plusSeconds(occupiedMinutes * 60L);
        if (specialistBusy(specialistId, start, end, excludeAppointmentId) || timeOffOverlaps(specialistId, start, end)) {
            throw new ApiException(HttpStatus.CONFLICT, "slot_taken", "The specialist is already booked at this time");
        }
    }

    private boolean isAvailable(ServiceContext service, List<UUID> candidates, Instant start, UUID excludeAppointmentId) {
        if (candidates.isEmpty()) return false;
        Instant end = start.plusSeconds(service.occupiedMinutes() * 60L);
        boolean anyFree = false;
        for (UUID candidate : candidates) {
            if (!specialistBusy(candidate, start, end, excludeAppointmentId) && !timeOffOverlaps(candidate, start, end)) {
                anyFree = true;
                break;
            }
        }
        if (!anyFree) return false;
        long overlapping = jdbc.sql("""
                        SELECT count(*) FROM appointment_request
                        WHERE partner_id = :partner AND status IN (%s)
                          AND (CAST(:exclude AS uuid) IS NULL OR id <> :exclude)
                          AND slot_start < :end AND :start < slot_end
                        """.formatted(LIVE_STATUSES))
                .param("partner", service.partnerId())
                .param("exclude", excludeAppointmentId)
                .param("start", start.atOffset(ZoneOffset.UTC))
                .param("end", end.atOffset(ZoneOffset.UTC))
                .query(Long.class)
                .single();
        return overlapping < candidates.size();
    }

    private boolean specialistBusy(UUID specialistId, Instant start, Instant end, UUID excludeAppointmentId) {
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

    private boolean timeOffOverlaps(UUID specialistId, Instant start, Instant end) {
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
