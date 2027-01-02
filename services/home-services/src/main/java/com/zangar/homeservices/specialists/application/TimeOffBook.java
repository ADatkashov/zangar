package com.zangar.homeservices.specialists.application;

import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.specialists.application.SpecialistDtos.TimeOff;
import com.zangar.homeservices.specialists.application.SpecialistDtos.TimeOffInput;
import com.zangar.homeservices.specialists.infrastructure.ScheduleRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/** The rules of a specialist's days off; who may change whose is the caller's business. */
@Component
public class TimeOffBook {
    private static final int LIMIT = 50;
    private final ScheduleRepository schedules;
    private final Clock clock;

    TimeOffBook(ScheduleRepository schedules, Clock clock) {
        this.schedules = schedules;
        this.clock = clock;
    }

    public List<TimeOff> list(UUID specialistId) {
        return schedules.timeOff(specialistId, today());
    }

    /** Orders already assigned inside the period stay assigned: moving them is a decision of the company. */
    public TimeOff add(UUID specialistId, TimeOffInput in) {
        LocalDate today = today();
        if (in.endsOn().isBefore(in.startsOn()) || in.endsOn().isBefore(today) || in.startsOn().isBefore(today.minusDays(31))
                || in.endsOn().isAfter(today.plusYears(2))) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_time_off", "The period must end today or later, within two years");
        }
        schedules.lockSpecialist(specialistId);
        if (schedules.timeOff(specialistId, today).size() >= LIMIT) {
            throw new ApiException(HttpStatus.CONFLICT, "too_many_periods", "Remove a period before adding another");
        }
        UUID id = UUID.randomUUID();
        schedules.addTimeOff(id, specialistId, in.startsOn(), in.endsOn());
        return new TimeOff(id, in.startsOn(), in.endsOn());
    }

    public void remove(UUID specialistId, UUID id) {
        if (!schedules.removeTimeOff(specialistId, id)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "time_off_not_found", "Period not found");
        }
    }

    private LocalDate today() {
        return LocalDate.ofInstant(clock.instant(), WireTime.ZONE);
    }
}
