package com.zangar.beauty.appointment.application;

import com.zangar.beauty.appointment.domain.Interval;
import com.zangar.beauty.appointment.domain.Occupancy;
import com.zangar.beauty.appointment.domain.SpecialistScheduleView;
import com.zangar.beauty.appointment.domain.SpecialistWeek;
import com.zangar.beauty.appointment.domain.UpcomingVisit;
import com.zangar.beauty.appointment.infrastructure.CommitmentRepository;
import com.zangar.beauty.appointment.infrastructure.OccupancyRepository;
import com.zangar.beauty.appointment.infrastructure.SpecialistScheduleRepository;
import com.zangar.beauty.appointment.infrastructure.TimeOffRepository;
import com.zangar.beauty.security.TenantAccess;
import com.zangar.beauty.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneId;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** A specialist's own hours and breaks: the salon edits them, the specialist reads them. */
@Service
public class SpecialistScheduleService {
    private static final Duration MARGIN = Duration.ofDays(1);
    private static final int LISTED = 10;

    private final SpecialistScheduleRepository schedules;
    private final CommitmentRepository commitments;
    private final OccupancyRepository occupancies;
    private final TimeOffRepository timeOffs;
    private final SlotsService slots;
    private final TenantAccess tenants;
    private final Clock clock;

    SpecialistScheduleService(SpecialistScheduleRepository schedules, CommitmentRepository commitments,
                              OccupancyRepository occupancies, TimeOffRepository timeOffs, SlotsService slots,
                              TenantAccess tenants, Clock clock) {
        this.schedules = schedules;
        this.commitments = commitments;
        this.occupancies = occupancies;
        this.timeOffs = timeOffs;
        this.slots = slots;
        this.tenants = tenants;
        this.clock = clock;
    }

    @Transactional(readOnly = true)
    public SpecialistScheduleView schedule(UUID partnerId, UUID specialistId) {
        requireOwn(partnerId, specialistId);
        SpecialistWeek week = week(partnerId, specialistId);
        return new SpecialistScheduleView(week.days(), week.breaks(), timeOffs.list(partnerId, specialistId));
    }

    /** Refused while an upcoming booking that fits today would no longer fit. */
    @Transactional
    public void replace(UUID partnerId, UUID specialistId, SpecialistWeek week) {
        requireOwn(partnerId, specialistId);
        week.requireValid();
        slots.lockSalon(partnerId);
        List<UpcomingVisit> upcoming = commitments.upcoming(partnerId, clock.instant());
        List<String> fitting = upcoming.stream().filter(visit -> fits(partnerId, specialistId, visit, upcoming))
                .map(UpcomingVisit::number).toList();
        schedules.replace(partnerId, specialistId, week);
        List<String> stranded = upcoming.stream()
                .filter(visit -> fitting.contains(visit.number()) && !fits(partnerId, specialistId, visit, upcoming))
                .map(UpcomingVisit::number).limit(LISTED).toList();
        if (!stranded.isEmpty()) {
            throw new ApiException(HttpStatus.CONFLICT, "schedule_conflicts_bookings",
                    "Upcoming bookings would fall outside working hours: " + String.join(", ", stranded));
        }
    }

    private boolean fits(UUID partnerId, UUID specialistId, UpcomingVisit visit, List<UpcomingVisit> all) {
        if (visit.specialistId() != null) {
            if (!visit.specialistId().equals(specialistId)) return true;
            ZoneId zone = schedules.weeks(List.of(partnerId)).stream()
                    .filter(w -> w.specialistId().equals(specialistId)).map(SpecialistScheduleRepository.Week::zone)
                    .findFirst().orElse(null);
            if (zone == null) return true;
            Interval time = visit.time();
            return week(partnerId, specialistId)
                    .offTimes(zone, time.start().atZone(zone).toLocalDate(), time.end().atZone(zone).toLocalDate())
                    .stream().noneMatch(time::overlaps);
        }
        Instant from = visit.time().start().minus(MARGIN);
        Instant to = visit.time().end().plus(MARGIN);
        Occupancy occupancy = occupancies.load(List.of(partnerId), from, to, null).get(partnerId);
        return occupancy.stillPlaceable(visit.time());
    }

    private SpecialistWeek week(UUID partnerId, UUID specialistId) {
        return schedules.weeks(List.of(partnerId)).stream()
                .filter(w -> w.specialistId().equals(specialistId))
                .map(SpecialistScheduleRepository.Week::hours)
                .findFirst().orElse(new SpecialistWeek(List.of(), List.of()));
    }

    private void requireOwn(UUID partnerId, UUID specialistId) {
        if (!tenants.ownSpecialist(partnerId, specialistId)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found");
        }
    }
}
