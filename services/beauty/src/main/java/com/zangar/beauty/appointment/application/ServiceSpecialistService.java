package com.zangar.beauty.appointment.application;

import com.zangar.beauty.appointment.domain.Interval;
import com.zangar.beauty.appointment.domain.Occupancy;
import com.zangar.beauty.appointment.domain.UpcomingVisit;
import com.zangar.beauty.appointment.infrastructure.CommitmentRepository;
import com.zangar.beauty.appointment.infrastructure.OccupancyRepository;
import com.zangar.beauty.appointment.infrastructure.ServiceSpecialistRepository;
import com.zangar.beauty.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Which specialists perform a service of the salon. An empty list means every specialist does. */
@Service
public class ServiceSpecialistService {
    private static final Duration MARGIN = Duration.ofDays(1);
    private static final int LISTED = 10;

    private final ServiceSpecialistRepository links;
    private final CommitmentRepository commitments;
    private final OccupancyRepository occupancies;
    private final SlotsService slots;
    private final Clock clock;

    ServiceSpecialistService(ServiceSpecialistRepository links, CommitmentRepository commitments,
                             OccupancyRepository occupancies, SlotsService slots, Clock clock) {
        this.links = links;
        this.commitments = commitments;
        this.occupancies = occupancies;
        this.slots = slots;
        this.clock = clock;
    }

    @Transactional(readOnly = true)
    public List<UUID> specialists(UUID partnerId, UUID serviceId) {
        requireOwn(partnerId, serviceId);
        return links.list(serviceId);
    }

    /** Refused while an upcoming "any specialist" booking would be left without one. Assigned visits stay as they are. */
    @Transactional
    public List<UUID> replace(UUID partnerId, UUID serviceId, List<UUID> specialistIds) {
        requireOwn(partnerId, serviceId);
        List<UUID> ids = specialistIds.stream().distinct().toList();
        if (!ids.isEmpty() && links.countOwnSpecialists(partnerId, ids) != ids.size()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "specialist_not_found", "Specialist not found");
        }
        slots.lockSalon(partnerId);
        List<UpcomingVisit> upcoming = commitments.upcoming(partnerId, clock.instant());
        List<UpcomingVisit> placeable = upcoming.stream().filter(visit -> placeable(partnerId, visit.time())).toList();
        links.replace(partnerId, serviceId, ids);
        List<String> stranded = placeable.stream().filter(visit -> !placeable(partnerId, visit.time()))
                .map(UpcomingVisit::number).limit(LISTED).toList();
        if (!stranded.isEmpty()) {
            throw new ApiException(HttpStatus.CONFLICT, "specialists_conflict_bookings",
                    "Upcoming bookings would be left without a specialist: " + String.join(", ", stranded));
        }
        return links.list(serviceId);
    }

    private boolean placeable(UUID partnerId, Interval time) {
        Occupancy occupancy = occupancies.load(List.of(partnerId), time.start().minus(MARGIN), time.end().plus(MARGIN),
                null).get(partnerId);
        return occupancy.stillPlaceable(time);
    }

    private void requireOwn(UUID partnerId, UUID serviceId) {
        if (!links.ownsService(partnerId, serviceId)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found");
        }
    }
}
