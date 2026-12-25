package com.zangar.homeservices.specialists.application;

import com.zangar.homeservices.specialists.application.SpecialistDtos.ScheduleDay;
import com.zangar.homeservices.specialists.infrastructure.ScheduleRepository;
import com.zangar.homeservices.specialists.infrastructure.SpecialistRepository;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.stereotype.Component;

/** What other modules may ask about specialists and working hours. Read-only. */
@Component
public class SpecialistDirectory {
    private final SpecialistRepository specialists;
    private final ScheduleRepository schedules;

    SpecialistDirectory(SpecialistRepository specialists, ScheduleRepository schedules) {
        this.specialists = specialists;
        this.schedules = schedules;
    }

    public boolean exists(UUID id) { return specialists.specialistExists(id); }

    public Optional<String> name(UUID id) { return specialists.specialistName(id); }

    /** Active and on shift, and employed by this partner. */
    public boolean assignable(UUID partnerId, UUID id) { return specialists.activeSpecialistOf(partnerId, id); }

    public UUID partnerOf(UUID specialistId) { return specialists.partnerOfSpecialist(specialistId); }

    public List<ScheduleDay> partnerSchedule(UUID partnerId) { return schedules.schedule(partnerId); }

    public boolean withinSchedule(UUID specialistId, OffsetDateTime slotStart, int slotMinutes) {
        return schedules.specialistWithinSchedule(specialistId, slotStart, slotMinutes);
    }

    public boolean slotHasAvailableSpecialist(UUID partnerId, Instant slotStart, int slotMinutes, UUID excludeBooking) {
        return schedules.slotHasAvailableSpecialist(partnerId, slotStart, slotMinutes, excludeBooking);
    }
}
