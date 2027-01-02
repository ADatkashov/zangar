package com.zangar.beauty.appointment.application;

import com.zangar.beauty.appointment.domain.WorkingDay;
import com.zangar.beauty.appointment.domain.Interval;
import com.zangar.beauty.appointment.infrastructure.CommitmentRepository;
import com.zangar.beauty.appointment.infrastructure.OccupancyRepository;
import com.zangar.beauty.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/**
 * Guards a specialist's time against promises already made. It opens no transaction: callers run it in the
 * transaction that changes the specialist's time, and it takes the salon lock that booking writers take.
 */
@Component
public class SpecialistCommitments {
    private static final Duration NEIGHBOURHOOD = Duration.ofDays(1);
    /** Longer than any bookable date, so every future booking is covered. */
    private static final Duration BOOKING_HORIZON = Duration.ofDays(366);

    private final CommitmentRepository commitments;
    private final OccupancyRepository occupancies;
    private final SlotsService slots;
    private final Clock clock;

    SpecialistCommitments(CommitmentRepository commitments, OccupancyRepository occupancies, SlotsService slots, Clock clock) {
        this.commitments = commitments;
        this.occupancies = occupancies;
        this.slots = slots;
        this.clock = clock;
    }

    /** Refuses with 409 when taking the specialist out of [from, to) would break a live booking. */
    public void requireFree(UUID partnerId, UUID specialistId, Instant from, Instant to) {
        slots.lockSalon(partnerId);
        Instant start = from.isBefore(clock.instant()) ? clock.instant() : from;
        if (!to.isAfter(start)) return;
        if (commitments.hasLiveVisit(partnerId, specialistId, start, to)) {
            throw conflict("The specialist has bookings at this time; reassign or cancel them first");
        }
        boolean coverable = occupancies
                .load(List.of(partnerId), start.minus(NEIGHBOURHOOD), to.plus(NEIGHBOURHOOD), null)
                .get(partnerId)
                .canBlock(new Interval(start, to), specialistId);
        if (!coverable) {
            throw conflict("Bookings without a chosen specialist need this specialist at this time");
        }
    }

    /** Refuses when any live or upcoming booking needs the specialist. */
    public void requireNoUpcoming(UUID partnerId, UUID specialistId) {
        Instant now = clock.instant();
        requireFree(partnerId, specialistId, now, now.plus(BOOKING_HORIZON));
    }

    /**
     * Refuses a new weekly schedule that would leave an upcoming booking, its buffer included, outside working
     * hours. Bookings already outside the current hours do not block further edits.
     */
    public void requireWithinSchedule(UUID partnerId, List<WorkingDay> days) {
        slots.lockSalon(partnerId);
        List<String> stranded = commitments.strandedBySchedule(partnerId, clock.instant(), days);
        if (!stranded.isEmpty()) {
            throw new ApiException(HttpStatus.CONFLICT, "schedule_conflicts_bookings",
                    "Upcoming bookings would fall outside working hours: " + String.join(", ", stranded));
        }
    }

    private static ApiException conflict(String message) {
        return new ApiException(HttpStatus.CONFLICT, "has_active_bookings", message);
    }
}
