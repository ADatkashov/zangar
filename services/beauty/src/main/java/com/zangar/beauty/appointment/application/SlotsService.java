package com.zangar.beauty.appointment.application;

import com.zangar.beauty.appointment.domain.SlotQuery;
import com.zangar.beauty.appointment.domain.WorkingWindow;
import java.util.HashMap;
import java.util.Map;
import java.util.Set;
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
    private final BookingSettings settings;

    public SlotsService(SlotRepository repository, OccupancyRepository occupancies, Clock clock, BookingSettings settings) {
        this.settings = settings;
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

    /** One account's new bookings, across salons. Take it after {@link #lockSalon}. */
    public void lockConsumer(String consumer) {
        repository.lockConsumer(consumer);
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

    /** The only masters who may take all of these services, or null when every master may. */
    public Set<UUID> performing(UUID partnerId, List<UUID> serviceIds) {
        return occupancies.performing(partnerId, serviceIds);
    }

    private List<Instant> grid(UUID partnerId, int occupiedMinutes, ZoneId zone, LocalDate date) {
        return repository.window(partnerId, date.getDayOfWeek().getValue())
                .map(window -> BookingPolicy.grid(occupiedMinutes, zone, date, window))
                .orElse(List.of());
    }

    /** Time zone of a booked visit that may still be moved. */
    public ZoneId rescheduleZone(UUID partnerId, List<UUID> serviceIds) {
        return repository.rescheduleZone(partnerId, serviceIds).map(ZoneId::of)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
    }

    /** Slots of one day for a consumer: nothing closer than the minimum lead time is offered. */
    @Transactional(readOnly = true)
    public List<SlotView> slots(List<UUID> serviceIds, UUID specialistId, LocalDate date, boolean consumerLead) {
        Visit visit = loadVisit(serviceIds);
        if (specialistId != null) requireSpecialist(visit.partnerId(), specialistId);
        return day(new SlotQuery(visit.partnerId(), visit.zone(), visit.occupiedMinutes(), specialistId, null, serviceIds), date,
                consumerLead ? settings.minLead() : Duration.ZERO);
    }

    /** Slots of one day; the excluded appointment does not occupy anything. */
    @Transactional(readOnly = true)
    public List<SlotView> day(SlotQuery query, LocalDate date, Duration lead) {
        if (!BookingPolicy.withinBookingWindow(date, LocalDate.now(clock.withZone(query.zone())))) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_slot", "The date is outside the booking window");
        }
        List<Instant> starts = grid(query.partnerId(), query.occupiedMinutes(), query.zone(), date);
        if (starts.isEmpty()) return List.of();
        Instant earliest = clock.instant().plus(lead);
        Occupancy occupancy = occupancy(query.partnerId(),
                interval(starts.getFirst(), query.occupiedMinutes()).start(),
                interval(starts.getLast(), query.occupiedMinutes()).end(), query.excludeAppointmentId());
        List<UUID> services = servicesOf(query);
        List<SlotView> out = new ArrayList<>();
        for (Instant start : starts) {
            boolean available = start.isAfter(earliest)
                    && occupancy.canTake(interval(start, query.occupiedMinutes()), query.specialistId(), services);
            out.add(new SlotView(start.atOffset(ZoneOffset.UTC), available));
        }
        return out;
    }

    /**
     * The earliest bookable start within the booking window for "any master" (key null) and for each listed
     * master, computed from one occupancy read.
     */
    @Transactional(readOnly = true)
    public Map<UUID, Instant> nextFree(UUID partnerId, ZoneId zone, int occupiedMinutes, List<UUID> specialistIds,
                                       boolean includeAny, List<UUID> serviceIds) {
        Map<Integer, WorkingWindow> week = repository.weeks(List.of(partnerId)).getOrDefault(partnerId, Map.of());
        Map<UUID, Instant> found = new HashMap<>();
        List<UUID> open = new ArrayList<>(specialistIds);
        if (includeAny) open.add(null);
        if (week.isEmpty() || open.isEmpty()) return found;
        Instant earliest = clock.instant().plus(settings.minLead());
        LocalDate today = LocalDate.now(clock.withZone(zone));
        LocalDate last = BookingPolicy.lastBookableDay(today);
        Occupancy occupancy = occupancy(partnerId, today.atStartOfDay(zone).toInstant(),
                last.plusDays(1).atStartOfDay(zone).toInstant(), null);
        for (LocalDate date = today; !date.isAfter(last) && !open.isEmpty(); date = date.plusDays(1)) {
            WorkingWindow window = week.get(date.getDayOfWeek().getValue());
            if (window == null) continue;
            for (Instant start : BookingPolicy.grid(occupiedMinutes, zone, date, window)) {
                if (!start.isAfter(earliest)) continue;
                Interval interval = interval(start, occupiedMinutes);
                open.removeIf(master -> {
                    if (!occupancy.canTake(interval, master, serviceIds)) return false;
                    found.put(master, start);
                    return true;
                });
                if (open.isEmpty()) break;
            }
        }
        return found;
    }

    /** The slot must be offered by the salon and still have room; call under the salon lock. */
    public void validateSlot(SlotQuery query, Instant start, Duration lead) {
        ZoneId zone = query.zone();
        LocalDate day = start.atZone(zone).toLocalDate();
        if (!start.isAfter(clock.instant().plus(lead))
                || !BookingPolicy.withinBookingWindow(day, LocalDate.now(clock.withZone(zone)))
                || !grid(query.partnerId(), query.occupiedMinutes(), zone, day).contains(start)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_slot", "The slot is not offered by this service");
        }
        if (query.specialistId() != null) requireSpecialist(query.partnerId(), query.specialistId());
        Interval interval = interval(start, query.occupiedMinutes());
        Occupancy occupancy = occupancy(query.partnerId(), interval.start(), interval.end(), query.excludeAppointmentId());
        List<UUID> services = servicesOf(query);
        requirePerforms(occupancy, query.specialistId(), services);
        if (!occupancy.canTake(interval, query.specialistId(), services)) {
            throw new ApiException(HttpStatus.CONFLICT, "slot_taken", "The slot is no longer available");
        }
    }

    /** Salon-side assignment of an existing visit; call under the salon lock. */
    public void assertSpecialistCanTake(UUID partnerId, UUID specialistId, Instant start, int occupiedMinutes,
                                        UUID excludeAppointmentId) {
        requireSpecialist(partnerId, specialistId);
        Interval interval = interval(start, occupiedMinutes);
        Occupancy occupancy = occupancy(partnerId, interval.start(), interval.end(), excludeAppointmentId);
        List<UUID> services = occupancies.servicesOf(excludeAppointmentId);
        requirePerforms(occupancy, specialistId, services);
        if (!occupancy.canTake(interval, specialistId, services)) {
            throw new ApiException(HttpStatus.CONFLICT, "slot_taken", "The specialist is already booked at this time");
        }
    }

    private List<UUID> servicesOf(SlotQuery query) {
        if (query.serviceIds() != null) return query.serviceIds();
        return query.excludeAppointmentId() == null ? List.of() : occupancies.servicesOf(query.excludeAppointmentId());
    }

    private static void requirePerforms(Occupancy occupancy, UUID specialistId, List<UUID> services) {
        if (specialistId != null && !occupancy.performs(specialistId, services)) {
            throw new ApiException(HttpStatus.CONFLICT, "specialist_cannot_perform",
                    "The specialist does not perform this service");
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
