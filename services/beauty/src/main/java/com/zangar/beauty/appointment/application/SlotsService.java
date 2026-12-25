package com.zangar.beauty.appointment.application;

import com.zangar.beauty.appointment.domain.BookingPolicy;
import com.zangar.beauty.appointment.domain.ServiceContext;
import com.zangar.beauty.appointment.domain.SlotView;
import com.zangar.beauty.appointment.domain.SpecialistCandidate;
import com.zangar.beauty.appointment.infrastructure.SlotRepository;
import com.zangar.beauty.web.ApiException;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Duration/buffer-aware slot generation for one Beauty service.
 * The database exclusion constraints are the final race guard; this service only explains availability.
 */
@Service
public class SlotsService {
    private final SlotRepository repository;
    private final Clock clock;

    public SlotsService(SlotRepository repository, Clock clock) {
        this.repository = repository;
        this.clock = clock;
    }

    public ServiceContext loadBookableService(UUID serviceId) {
        return repository.findBookableService(serviceId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
    }

    public SpecialistCandidate requireSpecialist(UUID partnerId, UUID specialistId) {
        SpecialistCandidate candidate = repository.findSpecialist(partnerId, specialistId)
                .orElseThrow(() -> new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "specialist_not_found", "Specialist not found"));
        if (!candidate.active() || !candidate.available()) {
            throw new ApiException(HttpStatus.CONFLICT, "specialist_not_available", "Specialist is not available");
        }
        return candidate;
    }

    private List<UUID> candidateSpecialists(ServiceContext service, UUID specialistId) {
        if (specialistId != null) {
            return List.of(requireSpecialist(service.partnerId(), specialistId).id());
        }
        return repository.availableSpecialistIds(service.partnerId());
    }

    private List<Instant> grid(ServiceContext service, LocalDate date) {
        return repository.window(service.partnerId(), date.getDayOfWeek().getValue())
                .map(window -> BookingPolicy.grid(service, date, window))
                .orElse(List.of());
    }

    @Transactional(readOnly = true)
    public List<SlotView> slots(UUID serviceId, UUID specialistId, LocalDate date) {
        ServiceContext service = loadBookableService(serviceId);
        List<UUID> candidates = candidateSpecialists(service, specialistId);
        LocalDate today = LocalDate.now(clock.withZone(service.zone()));
        if (!BookingPolicy.withinBookingWindow(date, today)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_slot", "The date is outside the booking window");
        }
        Instant now = clock.instant();
        List<SlotView> out = new ArrayList<>();
        for (Instant start : grid(service, date)) {
            boolean available = start.isAfter(now) && isAvailable(service, candidates, start, null);
            out.add(new SlotView(start.atOffset(ZoneOffset.UTC), available));
        }
        return out;
    }

    public void validateSlot(ServiceContext service, UUID specialistId, OffsetDateTime slotStart, UUID excludeAppointmentId) {
        Instant start = slotStart.toInstant();
        LocalDate day = start.atZone(service.zone()).toLocalDate();
        LocalDate today = LocalDate.now(clock.withZone(service.zone()));
        if (!start.isAfter(clock.instant()) || !BookingPolicy.withinBookingWindow(day, today)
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
        if (!isFree(specialistId, start, end, excludeAppointmentId)) {
            throw new ApiException(HttpStatus.CONFLICT, "slot_taken", "The specialist is already booked at this time");
        }
    }

    private boolean isFree(UUID specialistId, Instant start, Instant end, UUID excludeAppointmentId) {
        return !repository.specialistBusy(specialistId, start, end, excludeAppointmentId)
                && !repository.timeOffOverlaps(specialistId, start, end);
    }

    private boolean isAvailable(ServiceContext service, List<UUID> candidates, Instant start, UUID excludeAppointmentId) {
        if (candidates.isEmpty()) return false;
        Instant end = start.plusSeconds(service.occupiedMinutes() * 60L);
        if (candidates.stream().noneMatch(candidate -> isFree(candidate, start, end, excludeAppointmentId))) return false;
        return repository.overlappingAppointments(service.partnerId(), start, end, excludeAppointmentId) < candidates.size();
    }
}
