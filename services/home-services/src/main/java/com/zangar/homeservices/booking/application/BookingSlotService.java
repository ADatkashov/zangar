package com.zangar.homeservices.booking.application;

import com.zangar.homeservices.booking.infrastructure.BookingRepository;
import com.zangar.homeservices.booking.domain.Offer;
import com.zangar.homeservices.catalog.application.CatalogDtos.*;
import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.specialists.application.SpecialistDirectory;
import com.zangar.homeservices.specialists.application.SpecialistDtos.ScheduleDay;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

@Service
public class BookingSlotService {
    static final ZoneId ZONE = WireTime.ZONE;
    static final int HORIZON_DAYS = 60;

    private final BookingRepository repo;
    private final SpecialistDirectory specialists;
    private final Clock clock;
    private final OrderPolicyService policy;

    public BookingSlotService(BookingRepository repo, SpecialistDirectory specialists, Clock clock, OrderPolicyService policy) {
        this.repo = repo;
        this.specialists = specialists;
        this.clock = clock;
        this.policy = policy;
    }

    /** Every grid slot of the day is returned; busy and past slots are marked unavailable, never hidden. */
    public List<SlotView> slots(UUID serviceId, LocalDate date) {
        Offer offer = repo.offerForBooking(serviceId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
        LocalDate today = LocalDate.now(clock.withZone(ZONE));
        if (date.isBefore(today) || date.isAfter(today.plusDays(HORIZON_DAYS))) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "date_out_of_range", "Date is outside the booking window");
        }
        List<Instant> grid = gridFor(offer, date);
        if (grid.isEmpty()) return List.of();
        Set<Instant> busy = repo.liveSlots(offer.id(), grid.get(0), grid.get(grid.size() - 1).plusSeconds(1));
        Instant now = clock.instant().plus(policy.minLead()); // the operator's minimum lead time (slot 110)
        List<SlotView> out = new ArrayList<>();
        for (Instant s : grid) {
            // A slot nobody can actually staff is shown unavailable, never hidden (B10 availability).
            boolean available = s.isAfter(now) && !busy.contains(s)
                    && specialists.slotHasAvailableSpecialist(offer.partnerId(), s, offer.slotMinutes(), null);
            out.add(new SlotView(WireTime.iso(s), available));
        }
        return out;
    }

    /** The offer's grid narrowed by the partner's work schedule (no schedule rows = unchanged). */
    private List<Instant> gridFor(Offer o, LocalDate date) {
        List<ScheduleDay> schedule = specialists.partnerSchedule(o.partnerId());
        if (schedule.isEmpty()) return grid(o, date);
        ScheduleDay day = schedule.stream().filter(d -> d.weekday() == date.getDayOfWeek().getValue()).findFirst().orElse(null);
        if (day == null) return List.of();
        LocalTime from = LocalTime.parse(day.start()), to = LocalTime.parse(day.end());
        return grid(o, date).stream().filter(i -> {
            LocalTime t = i.atZone(ZONE).toLocalTime();
            return !t.isBefore(from) && !t.plusMinutes(o.slotMinutes()).isAfter(to);
        }).toList();
    }

    static List<Instant> grid(Offer o, LocalDate date) {
        List<Instant> out = new ArrayList<>();
        LocalTime t = o.workStart();
        while (!t.plusMinutes(o.slotMinutes()).isAfter(o.workEnd()) && t.plusMinutes(o.slotMinutes()).isAfter(t)) {
            out.add(ZonedDateTime.of(date, t, ZONE).toInstant());
            t = t.plusMinutes(o.slotMinutes());
        }
        return out;
    }

    /** A moved order keeps its specialist, so that specialist must work at the new time and be free then. */
    public void requireAssignedSpecialistFree(UUID bookingId, Instant slot, int slotMinutes) {
        repo.assignedSpecialist(bookingId).ifPresent(specialist -> {
            // the company has to assign another specialist before the order can move
            if (!specialists.mayKeepJobs(specialist)) {
                throw new ApiException(HttpStatus.CONFLICT, "specialist_unavailable", "The assigned specialist is not available; the company must assign another");
            }
            if (!specialists.withinSchedule(specialist, slot.atOffset(java.time.ZoneOffset.UTC), slotMinutes)
                    || !specialists.claimTime(specialist, slot, slotMinutes, bookingId)) {
                throw new ApiException(HttpStatus.CONFLICT, "slot_taken", "The assigned specialist is not free at this time");
            }
        });
    }

    /** Customers cannot book or move to a slot closer than the operator's minimum lead time; partners are not limited. */
    public void requireLeadTime(String role, Instant slot) {
        if ("consumer".equals(role) && !slot.isAfter(clock.instant().plus(policy.minLead()))) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_slot", "The slot is too soon to be booked");
        }
    }

    public void requireAvailable(Offer offer, Instant slot, UUID excludedBookingId) {
        LocalDate day = slot.atZone(ZONE).toLocalDate();
        LocalDate today = LocalDate.now(clock.withZone(ZONE));
        if (!slot.isAfter(clock.instant()) || day.isAfter(today.plusDays(HORIZON_DAYS)) || !gridFor(offer, day).contains(slot)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_slot", "The slot is not offered by this service");
        }
        if (!specialists.slotHasAvailableSpecialist(offer.partnerId(), slot, offer.slotMinutes(), excludedBookingId)) {
            throw new ApiException(HttpStatus.CONFLICT, "no_specialist_available", "No specialist is available at this time");
        }
    }
}
