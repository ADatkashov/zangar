package com.zangar.beauty.appointment.application;

import com.zangar.beauty.appointment.domain.BookingPolicy;
import com.zangar.beauty.appointment.domain.Interval;
import com.zangar.beauty.appointment.domain.Occupancy;
import com.zangar.beauty.appointment.domain.ServiceContext;
import com.zangar.beauty.appointment.domain.SlotView;
import com.zangar.beauty.appointment.domain.SpecialistCandidate;
import com.zangar.beauty.appointment.domain.Visit;
import com.zangar.beauty.appointment.infrastructure.OccupancyRepository;
import com.zangar.beauty.appointment.infrastructure.SlotRepository;
import com.zangar.beauty.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Duration/buffer-aware slot generation and capacity checks of a Beauty salon.
 * Writers call {@link #lockSalon} first; the exclusion constraints remain the last guard per master.
 */
@Service
public class SlotsService {
    /** "Any master" visits are placed together with their neighbours of the same day. */
    private static final Duration NEIGHBOURHOOD = Duration.ofDays(1);

    private final SlotRepository repository;
    private final OccupancyRepository occupancies;
    private final Clock clock;

    public SlotsService(SlotRepository repository, OccupancyRepository occupancies, Clock clock) {
        this.repository = repository;
        this.occupancies = occupancies;
        this.clock = clock;
    }

    public Visit loadVisit(List<UUID> serviceIds) {
        List<ServiceContext> services = serviceIds.stream()
                .map(id -> repository.findBookableService(id)
                        .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found")))
                .toList();
        return Visit.of(services);
    }

    public void lockSalon(UUID partnerId) {
        repository.lockSalon(partnerId);
    }

    public void requireSpecialist(UUID partnerId, UUID specialistId) {
        SpecialistCandidate candidate = repository.findSpecialist(partnerId, specialistId)
                .orElseThrow(() -> new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "specialist_not_found", "Specialist not found"));
        if (!candidate.active() || !candidate.available()) {
            throw new ApiException(HttpStatus.CONFLICT, "specialist_not_available", "Specialist is not available");
        }
    }

    private List<Instant> grid(UUID partnerId, int occupiedMinutes, ZoneId zone, LocalDate date) {
        return repository.window(partnerId, date.getDayOfWeek().getValue())
                .map(window -> BookingPolicy.grid(occupiedMinutes, zone, date, window))
                .orElse(List.of());
    }

    @Transactional(readOnly = true)
    public List<SlotView> slots(List<UUID> serviceIds, UUID specialistId, LocalDate date) {
        Visit visit = loadVisit(serviceIds);
        if (specialistId != null) requireSpecialist(visit.partnerId(), specialistId);
        if (!BookingPolicy.withinBookingWindow(date, LocalDate.now(clock.withZone(visit.zone())))) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_slot", "The date is outside the booking window");
        }
        List<Instant> starts = grid(visit.partnerId(), visit.occupiedMinutes(), visit.zone(), date);
        if (starts.isEmpty()) return List.of();
        Instant now = clock.instant();
        Occupancy occupancy = occupancy(visit.partnerId(),
                interval(starts.getFirst(), visit.occupiedMinutes()).start(),
                interval(starts.getLast(), visit.occupiedMinutes()).end(), null);
        List<SlotView> out = new ArrayList<>();
        for (Instant start : starts) {
            boolean available = start.isAfter(now)
                    && occupancy.canTake(interval(start, visit.occupiedMinutes()), specialistId);
            out.add(new SlotView(start.atOffset(ZoneOffset.UTC), available));
        }
        return out;
    }

    /** The slot must be offered by the salon and still have room; call under the salon lock. */
    public void validateSlot(UUID partnerId, ZoneId zone, int occupiedMinutes, UUID specialistId, Instant start,
                             UUID excludeAppointmentId) {
        LocalDate day = start.atZone(zone).toLocalDate();
        if (!start.isAfter(clock.instant()) || !BookingPolicy.withinBookingWindow(day, LocalDate.now(clock.withZone(zone)))
                || !grid(partnerId, occupiedMinutes, zone, day).contains(start)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_slot", "The slot is not offered by this service");
        }
        if (specialistId != null) requireSpecialist(partnerId, specialistId);
        Interval interval = interval(start, occupiedMinutes);
        if (!occupancy(partnerId, interval.start(), interval.end(), excludeAppointmentId).canTake(interval, specialistId)) {
            throw new ApiException(HttpStatus.CONFLICT, "slot_taken", "The slot is no longer available");
        }
    }

    /** Salon-side assignment of an existing visit; call under the salon lock. */
    public void assertSpecialistCanTake(UUID partnerId, UUID specialistId, Instant start, int occupiedMinutes,
                                        UUID excludeAppointmentId) {
        requireSpecialist(partnerId, specialistId);
        Interval interval = interval(start, occupiedMinutes);
        if (!occupancy(partnerId, interval.start(), interval.end(), excludeAppointmentId).canTake(interval, specialistId)) {
            throw new ApiException(HttpStatus.CONFLICT, "slot_taken", "The specialist is already booked at this time");
        }
    }

    private Occupancy occupancy(UUID partnerId, Instant from, Instant to, UUID excludeAppointmentId) {
        return occupancies.load(List.of(partnerId), from.minus(NEIGHBOURHOOD), to.plus(NEIGHBOURHOOD), excludeAppointmentId)
                .get(partnerId);
    }

    private static Interval interval(Instant start, int minutes) {
        return new Interval(start, start.plusSeconds(minutes * 60L));
    }
}
