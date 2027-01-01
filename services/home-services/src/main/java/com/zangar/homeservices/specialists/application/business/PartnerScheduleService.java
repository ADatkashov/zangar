package com.zangar.homeservices.specialists.application.business;

import com.zangar.homeservices.partners.application.PartnerAccess;
import com.zangar.homeservices.partners.domain.Permission;
import com.zangar.homeservices.specialists.application.SpecialistDtos.TimeOff;
import com.zangar.homeservices.specialists.application.SpecialistDtos.TimeOffInput;
import com.zangar.homeservices.specialists.application.TimeOffBook;
import com.zangar.homeservices.specialists.application.SpecialistDtos.Schedule;
import com.zangar.homeservices.specialists.application.SpecialistDtos.ScheduleDay;
import com.zangar.homeservices.specialists.infrastructure.ScheduleRepository;
import com.zangar.homeservices.specialists.infrastructure.SpecialistRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.LocalTime;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Weekly working hours of a company and of each of its specialists. */
@Service
public class PartnerScheduleService {
    private final ScheduleRepository schedules;
    private final SpecialistRepository repo;
    private final PartnerAccess partners;
    private final TimeOffBook timeOff;

    PartnerScheduleService(ScheduleRepository schedules, SpecialistRepository repo, PartnerAccess partners, TimeOffBook timeOff) {
        this.timeOff = timeOff;
        this.schedules = schedules;
        this.repo = repo;
        this.partners = partners;
    }

    public Schedule schedule(String subject) { return new Schedule(schedules.schedule(partners.require(subject, Permission.SCHEDULE_READ))); }

    private static void validateScheduleDays(List<ScheduleDay> days) {
        java.util.Set<Integer> seen = new java.util.HashSet<>();
        for (ScheduleDay d : days) {
            if (!seen.add(d.weekday())) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_schedule", "A weekday may appear once");
            if (!LocalTime.parse(d.end()).isAfter(LocalTime.parse(d.start()))) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_schedule", "The end must be after the start");
            }
        }
    }

    @Transactional
    public Schedule replaceSchedule(String subject, Schedule req) {
        UUID partner = partners.require(subject, Permission.SCHEDULE_WRITE);
        validateScheduleDays(req.days());
        schedules.replaceSchedule(partner, req.days().stream().sorted(java.util.Comparator.comparing(ScheduleDay::weekday)).toList());
        return new Schedule(schedules.schedule(partner));
    }

    /** Weekly hours of one own specialist; empty means no personal restriction. Another tenant's specialist is a 404. */
    public Schedule specialistSchedule(String subject, UUID specialistId) {
        UUID partner = partners.require(subject, Permission.SCHEDULE_READ);
        repo.specialistOf(partner, specialistId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found"));
        return new Schedule(schedules.specialistSchedule(specialistId));
    }

    @Transactional
    public Schedule replaceSpecialistSchedule(String subject, UUID specialistId, Schedule req) {
        UUID partner = partners.require(subject, Permission.SCHEDULE_WRITE);
        repo.specialistOf(partner, specialistId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found"));
        validateScheduleDays(req.days());
        schedules.replaceSpecialistSchedule(specialistId, req.days().stream().sorted(java.util.Comparator.comparing(ScheduleDay::weekday)).toList());
        return new Schedule(schedules.specialistSchedule(specialistId));
    }

    public List<TimeOff> timeOff(String subject, UUID specialistId) {
        return timeOff.list(own(subject, specialistId, Permission.SCHEDULE_READ));
    }

    @Transactional
    public TimeOff addTimeOff(String subject, UUID specialistId, TimeOffInput in) {
        return timeOff.add(own(subject, specialistId, Permission.SCHEDULE_WRITE), in);
    }

    @Transactional
    public void removeTimeOff(String subject, UUID specialistId, UUID id) {
        timeOff.remove(own(subject, specialistId, Permission.SCHEDULE_WRITE), id);
    }

    private UUID own(String subject, UUID specialistId, Permission permission) {
        repo.specialistOf(partners.require(subject, permission), specialistId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found"));
        return specialistId;
    }
}
