package com.zangar.beauty.appointment.application;

import com.zangar.beauty.appointment.domain.BookingPolicy;
import com.zangar.beauty.appointment.domain.Interval;
import com.zangar.beauty.appointment.domain.Occupancy;
import com.zangar.beauty.appointment.domain.SalonDay;
import com.zangar.beauty.appointment.domain.WorkingWindow;
import com.zangar.beauty.appointment.infrastructure.OccupancyRepository;
import com.zangar.beauty.appointment.infrastructure.SlotRepository;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Which salons still have a free slot today, for many salons with a fixed number of queries. */
@Service
public class SalonAvailabilityService {
    private final SlotRepository slots;
    private final OccupancyRepository occupancies;
    private final Clock clock;
    private final BookingSettings settings;

    SalonAvailabilityService(SlotRepository slots, OccupancyRepository occupancies, Clock clock,
                             BookingSettings settings) {
        this.settings = settings;
        this.slots = slots;
        this.occupancies = occupancies;
        this.clock = clock;
    }

    @Transactional(readOnly = true)
    public Set<UUID> openToday(List<SalonDay> salons) {
        if (salons.isEmpty()) return Set.of();
        Instant now = clock.instant();
        List<UUID> ids = salons.stream().map(SalonDay::partnerId).toList();
        Map<UUID, Map<Integer, WorkingWindow>> weeks = slots.weeks(ids);
        // "Today" of any time zone lies within this range.
        Map<UUID, Occupancy> occupied = occupancies.load(ids, now.minus(Duration.ofDays(1)), now.plus(Duration.ofDays(2)), null);
        return salons.stream()
                .filter(salon -> hasFreeSlot(salon, weeks.getOrDefault(salon.partnerId(), Map.of()), occupied.get(salon.partnerId()), now))
                .map(SalonDay::partnerId)
                .collect(Collectors.toSet());
    }

    private boolean hasFreeSlot(SalonDay salon, Map<Integer, WorkingWindow> week, Occupancy occupancy, Instant now) {
        LocalDate today = LocalDate.now(clock.withZone(salon.zone()));
        WorkingWindow window = week.get(today.getDayOfWeek().getValue());
        if (window == null) return false;
        return BookingPolicy.grid(salon.shortestMinutes(), salon.zone(), today, window).stream()
                .filter(start -> start.isAfter(now.plus(settings.minLead())))
                .anyMatch(start -> occupancy.canTake(new Interval(start, start.plusSeconds(salon.shortestMinutes() * 60L)), null));
    }
}
