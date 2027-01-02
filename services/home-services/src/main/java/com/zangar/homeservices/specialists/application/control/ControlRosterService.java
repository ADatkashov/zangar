package com.zangar.homeservices.specialists.application.control;

import com.zangar.homeservices.partners.application.ControlPartnerService;
import com.zangar.homeservices.shared.ControlEventLog;
import com.zangar.homeservices.specialists.application.SpecialistDtos.ControlSpecialistView;
import com.zangar.homeservices.specialists.application.SpecialistDtos.CreateSpecialist;
import com.zangar.homeservices.specialists.application.SpecialistDtos.LinkSpecialist;
import com.zangar.homeservices.specialists.application.SpecialistDtos.Schedule;
import com.zangar.homeservices.specialists.application.SpecialistDtos.SpecialistView;
import com.zangar.homeservices.specialists.infrastructure.ScheduleRepository;
import com.zangar.homeservices.specialists.infrastructure.SpecialistRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Control's view of the companies' specialists: listing, creating, linking accounts and reading hours. */
@Service
public class ControlRosterService {
    private final SpecialistRepository specialists;
    private final ScheduleRepository schedules;
    private final ControlPartnerService partners;

    private final ControlEventLog audit;

    ControlRosterService(SpecialistRepository specialists, ScheduleRepository schedules, ControlPartnerService partners,
                         ControlEventLog audit) {
        this.audit = audit;
        this.specialists = specialists;
        this.schedules = schedules;
        this.partners = partners;
    }

    @Transactional
    public SpecialistView createSpecialist(Jwt actor, UUID partnerId, CreateSpecialist req) {
        if (!partners.exists(partnerId)) throw new ApiException(HttpStatus.NOT_FOUND, "partner_not_found", "Partner not found");
        String sub = req.memberSubject() == null || req.memberSubject().isBlank() ? null : req.memberSubject().strip();
        try {
            UUID id = specialists.createSpecialist(partnerId, req.name().strip(), sub);
            audit.record(actor, "specialist.created", id);
            return new SpecialistView(id, req.name().strip(), sub != null, true, true, null, null, null, null, null, null, false, false);
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "already_linked", "The subject already belongs to a specialist");
        }
    }


    public List<SpecialistView> controlSpecialists(UUID partnerId) {
        if (!partners.exists(partnerId)) throw new ApiException(HttpStatus.NOT_FOUND, "partner_not_found", "Partner not found");
        return specialists.specialistsOf(partnerId);
    }

    @Transactional
    public SpecialistView linkSpecialist(Jwt actor, UUID partnerId, UUID id, LinkSpecialist req) {
        String subject = req.memberSubject().strip();
        try {
            var linked = specialists.linkSpecialist(partnerId, id, subject);
            if (linked.isPresent()) {
                audit.record(actor, "specialist.account_linked", id);
                return linked.get();
            }
            var existing = specialists.specialistLinkedTo(partnerId, id, subject);
            if (existing.isPresent()) return existing.get();
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "already_linked", "The subject already belongs to a specialist");
        }
        specialists.specialistOf(partnerId, id).orElseThrow(() ->
                new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found"));
        throw new ApiException(HttpStatus.CONFLICT, "specialist_already_linked", "The specialist already has an account");
    }

    public List<ControlSpecialistView> controlSpecialists() { return specialists.controlSpecialists(); }

    /** Read-only weekly schedule of one specialist for Control (slot 035); empty = no personal restriction. */
    public Schedule controlSpecialistSchedule(UUID specialistId) {
        if (!specialists.specialistExists(specialistId)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found");
        }
        return new Schedule(schedules.specialistSchedule(specialistId));
    }
}
