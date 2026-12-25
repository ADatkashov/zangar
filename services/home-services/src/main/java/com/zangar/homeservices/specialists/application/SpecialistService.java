package com.zangar.homeservices.specialists.application;

import com.zangar.homeservices.booking.application.BookingAccess;
import com.zangar.homeservices.booking.infrastructure.BookingScheduleRepository;
import com.zangar.homeservices.specialists.application.SpecialistDtos.*;
import com.zangar.homeservices.specialists.infrastructure.SpecialistRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalTime;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class SpecialistService {
    private final SpecialistRepository repo;
    private final BookingScheduleRepository schedules;
    private final BookingAccess access;
    private final Clock clock;
    private final com.zangar.homeservices.account.infrastructure.IdentityAdminClient identities;
    private final InviteNotifier invites;

    public SpecialistService(SpecialistRepository repo, BookingScheduleRepository schedules, BookingAccess access,
                      Clock clock, com.zangar.homeservices.account.infrastructure.IdentityAdminClient identities, InviteNotifier invites) {
        this.repo = repo;
        this.schedules = schedules;
        this.access = access;
        this.clock = clock;
        this.identities = identities;
        this.invites = invites;
    }

    public List<SpecialistView> specialists(String subject) { return repo.specialistsOf(access.partner(subject, com.zangar.homeservices.partners.domain.Permission.SCHEDULE_READ)); }

    private static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value.strip();
    }

    @Transactional
    public SpecialistView partnerCreateSpecialist(String subject, PartnerCreateSpecialist req) {
        UUID partner = access.partner(subject, com.zangar.homeservices.partners.domain.Permission.SCHEDULE_WRITE);
        UUID id = repo.createSpecialist(partner, req.name().strip(), null,
                blankToNull(req.phone()), blankToNull(req.specialtyRu()), blankToNull(req.specialtyKk()),
                blankToNull(req.specialtyEn()), req.experienceYears());
        return new SpecialistView(id, req.name().strip(), false, true, true,
                blankToNull(req.phone()), blankToNull(req.specialtyRu()), blankToNull(req.specialtyKk()),
                blankToNull(req.specialtyEn()), req.experienceYears(), null, false, false);
    }

    /** B13 invite validity: a week to confirm the number in ZANGAR Pro. */
    static final Duration INVITE_WINDOW = Duration.ofDays(7);

    /**
     * Invites a master by phone (B13): creates the unlinked, off-shift specialist row with a pending
     * invite and hands delivery to the invite seam (mock on DEV/TEST). The master confirms possession
     * of the number through the Keycloak phone OTP in Pro; acceptance auto-links (see acceptInvite).
     * The same phone already present at this partner is a conflict, whatever its link state.
     */
    @Transactional
    public SpecialistView inviteSpecialist(String subject, InviteSpecialist req) {
        UUID partner = access.partner(subject, com.zangar.homeservices.partners.domain.Permission.SCHEDULE_WRITE);
        String phone = req.phone().strip();
        if (repo.specialistWithPhone(partner, phone).isPresent()) {
            throw new ApiException(HttpStatus.CONFLICT, "specialist_already_exists", "A specialist with this phone already exists");
        }
        Instant now = clock.instant();
        UUID id = repo.createInvitedSpecialist(partner, req.name().strip(), phone,
                blankToNull(req.specialtyRu()), blankToNull(req.specialtyKk()), blankToNull(req.specialtyEn()),
                req.experienceYears(), now.plus(INVITE_WINDOW), now, invites.mode());
        invites.invited(id, partner);
        return repo.specialistOf(partner, id).orElseThrow(BookingAccess::notFound);
    }

    /** Re-sends an outstanding invite: refreshes expiry and delivery stamp. Linked rows are refused. */
    @Transactional
    public SpecialistView resendInvite(String subject, UUID id) {
        UUID partner = access.partner(subject, com.zangar.homeservices.partners.domain.Permission.SCHEDULE_WRITE);
        SpecialistView current = repo.specialistOf(partner, id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found"));
        if (current.linked()) {
            throw new ApiException(HttpStatus.CONFLICT, "already_linked", "The specialist account is already linked");
        }
        if (!current.active()) {
            throw new ApiException(HttpStatus.CONFLICT, "specialist_deactivated", "The specialist was deactivated by the company");
        }
        Instant now = clock.instant();
        repo.refreshInvite(id, now.plus(INVITE_WINDOW), now, invites.mode());
        invites.invited(id, partner);
        return repo.specialistOf(partner, id).orElseThrow(BookingAccess::notFound);
    }

    /**
     * B13 acceptance, called by the Pro app right after sign-in: the token subject's verified phone
     * (read from Identity, never from the request) auto-links the single outstanding invite for that
     * number. Already-linked subjects get their profile back idempotently; deactivation loses only
     * this company's access — the Pro account itself keeps working.
     */
    @Transactional
    public ProMeView acceptInvite(String subject) {
        if (repo.specialistViewOfSubject(subject).isPresent()) {
            return proMe(subject);
        }
        String phone = identities.verifiedPhone(subject)
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "invite_phone_not_verified", "No verified phone on this account"));
        var pending = repo.pendingInvitesForPhone(phone, clock.instant());
        if (pending.isEmpty()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "invite_not_found", "No invitation for this phone number");
        }
        if (pending.size() > 1) {
            throw new ApiException(HttpStatus.CONFLICT, "invite_conflict", "Several invitations match this phone number");
        }
        if (repo.linkInvitedSpecialist(pending.get(0).id(), subject).isEmpty()) {
            throw new ApiException(HttpStatus.CONFLICT, "already_linked", "The invitation was already claimed");
        }
        return proMe(subject);
    }

    @Transactional
    public SpecialistView updateSpecialist(String subject, UUID id, UpdateSpecialist req) {
        UUID partner = access.partner(subject, com.zangar.homeservices.partners.domain.Permission.SCHEDULE_WRITE);
        SpecialistView current = repo.specialistOf(partner, id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found"));
        if (current.active() && !req.active() && repo.liveJobsOf(id) > 0) {
            throw new ApiException(HttpStatus.CONFLICT, "has_live_jobs", "Reassign the specialist's current jobs first");
        }
        repo.updateSpecialist(partner, id, req.name().strip(), req.active(), req.available(),
                blankToNull(req.phone()), blankToNull(req.specialtyRu()), blankToNull(req.specialtyKk()),
                blankToNull(req.specialtyEn()), req.experienceYears());
        return repo.specialistOf(partner, id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found"));
    }

    public Schedule schedule(String subject) { return new Schedule(schedules.schedule(access.partner(subject, com.zangar.homeservices.partners.domain.Permission.SCHEDULE_READ))); }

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
        UUID partner = access.partner(subject, com.zangar.homeservices.partners.domain.Permission.SCHEDULE_WRITE);
        validateScheduleDays(req.days());
        schedules.replaceSchedule(partner, req.days().stream().sorted(java.util.Comparator.comparing(ScheduleDay::weekday)).toList());
        return new Schedule(schedules.schedule(partner));
    }

    /** Weekly hours of one own specialist; empty means no personal restriction. Another tenant's specialist is a 404. */
    public Schedule specialistSchedule(String subject, UUID specialistId) {
        UUID partner = access.partner(subject, com.zangar.homeservices.partners.domain.Permission.SCHEDULE_READ);
        repo.specialistOf(partner, specialistId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found"));
        return new Schedule(schedules.specialistSchedule(specialistId));
    }

    @Transactional
    public Schedule replaceSpecialistSchedule(String subject, UUID specialistId, Schedule req) {
        UUID partner = access.partner(subject, com.zangar.homeservices.partners.domain.Permission.SCHEDULE_WRITE);
        repo.specialistOf(partner, specialistId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found"));
        validateScheduleDays(req.days());
        schedules.replaceSpecialistSchedule(specialistId, req.days().stream().sorted(java.util.Comparator.comparing(ScheduleDay::weekday)).toList());
        return new Schedule(schedules.specialistSchedule(specialistId));
    }

    /** The calling specialist's profile: company name and rating are resolved server-side, never client-chosen. */
    public ProMeView proMe(String subject) {
        SpecialistView me = repo.specialistViewOfSubject(subject)
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_specialist", "No specialist account is linked"));
        if (!me.active()) {
            throw new ApiException(HttpStatus.FORBIDDEN, "specialist_deactivated", "The specialist account was deactivated by the company");
        }
        if (me.restricted()) {
            throw new ApiException(HttpStatus.FORBIDDEN, "account_restricted", "The specialist account is temporarily restricted");
        }
        var stats = repo.ratingStatsOf(me.id());
        return new ProMeView(me.id(), me.name(), repo.partnerNameOfSpecialist(me.id()), me.active(), me.available(),
                stats.publishedAvg(), stats.publishedReviews(), stats.totalReviews(), repo.completedJobsOf(me.id()),
                me.specialtyRu(), me.specialtyKk(), me.specialtyEn(), me.verified(), me.experienceYears());
    }

    @Transactional
    public ProMeView setProAvailability(String subject, AvailabilityInput req) {
        UUID sp = access.specialist(subject);
        repo.setSpecialistAvailable(sp, req.available());
        return proMe(subject);
    }

    /** The employing partner's working schedule, read-only for the specialist (the company owns it). */
    public Schedule proSchedule(String subject) {
        return new Schedule(schedules.schedule(repo.partnerOfSpecialist(access.specialist(subject))));
    }
}
