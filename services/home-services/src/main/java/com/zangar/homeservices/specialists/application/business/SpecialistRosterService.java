package com.zangar.homeservices.specialists.application.business;

import com.zangar.homeservices.partners.application.PartnerAccess;
import com.zangar.homeservices.partners.domain.Permission;
import com.zangar.homeservices.specialists.application.InviteNotifier;
import com.zangar.homeservices.specialists.application.SpecialistDirectory;
import com.zangar.homeservices.specialists.application.SpecialistDtos.InviteSpecialist;
import com.zangar.homeservices.specialists.application.SpecialistDtos.PartnerCreateSpecialist;
import com.zangar.homeservices.specialists.application.SpecialistDtos.SpecialistView;
import com.zangar.homeservices.specialists.application.SpecialistDtos.UpdateSpecialist;
import com.zangar.homeservices.specialists.infrastructure.SpecialistRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** A company's own roster: listing, adding, inviting and updating its specialists. */
@Service
public class SpecialistRosterService {
    /** B13 invite validity: a week to confirm the number in ZANGAR Pro. */
    static final Duration INVITE_WINDOW = Duration.ofDays(7);

    private final SpecialistRepository repo;
    private final PartnerAccess partners;
    private final Clock clock;
    private final InviteNotifier invites;
    private final SpecialistDirectory directory;

    SpecialistRosterService(SpecialistRepository repo, PartnerAccess partners, Clock clock, InviteNotifier invites,
                            SpecialistDirectory directory) {
        this.directory = directory;
        this.repo = repo;
        this.partners = partners;
        this.clock = clock;
        this.invites = invites;
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "booking_not_found", "Booking request not found");
    }

    public List<SpecialistView> specialists(String subject) { return repo.specialistsOf(partners.require(subject, Permission.SCHEDULE_READ)); }

    private static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value.strip();
    }

    @Transactional
    public SpecialistView partnerCreateSpecialist(String subject, PartnerCreateSpecialist req) {
        UUID partner = partners.require(subject, Permission.SCHEDULE_WRITE);
        UUID id = repo.createSpecialist(partner, req.name().strip(), null,
                blankToNull(req.phone()), blankToNull(req.specialtyRu()), blankToNull(req.specialtyKk()),
                blankToNull(req.specialtyEn()), req.experienceYears());
        return new SpecialistView(id, req.name().strip(), false, true, true,
                blankToNull(req.phone()), blankToNull(req.specialtyRu()), blankToNull(req.specialtyKk()),
                blankToNull(req.specialtyEn()), req.experienceYears(), null, false, false);
    }

    /**
     * Invites a master by phone (B13): creates the unlinked, off-shift specialist row with a pending
     * invite and hands delivery to the invite seam (mock on DEV/TEST). The master confirms possession
     * of the number through the Keycloak phone OTP in Pro; acceptance auto-links (see acceptInvite).
     * The same phone already present at this partner is a conflict, whatever its link state.
     */
    @Transactional
    public SpecialistView inviteSpecialist(String subject, InviteSpecialist req) {
        UUID partner = partners.require(subject, Permission.SCHEDULE_WRITE);
        String phone = req.phone().strip();
        if (repo.specialistWithPhone(partner, phone).isPresent()) {
            throw new ApiException(HttpStatus.CONFLICT, "specialist_already_exists", "A specialist with this phone already exists");
        }
        Instant now = clock.instant();
        UUID id = repo.createInvitedSpecialist(partner, req.name().strip(), phone,
                blankToNull(req.specialtyRu()), blankToNull(req.specialtyKk()), blankToNull(req.specialtyEn()),
                req.experienceYears(), now.plus(INVITE_WINDOW), now, invites.mode());
        invites.invited(id, partner);
        return repo.specialistOf(partner, id).orElseThrow(SpecialistRosterService::notFound);
    }

    /** Re-sends an outstanding invite: refreshes expiry and delivery stamp. Linked rows are refused. */
    @Transactional
    public SpecialistView resendInvite(String subject, UUID id) {
        UUID partner = partners.require(subject, Permission.SCHEDULE_WRITE);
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
        return repo.specialistOf(partner, id).orElseThrow(SpecialistRosterService::notFound);
    }

    @Transactional
    public SpecialistView updateSpecialist(String subject, UUID id, UpdateSpecialist req) {
        UUID partner = partners.require(subject, Permission.SCHEDULE_WRITE);
        if (!req.active()) directory.lock(id); // before reading: an assignment in progress must be counted
        SpecialistView current = repo.specialistOf(partner, id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found"));
        if (current.active() && !req.active() && repo.liveJobsOf(id) > 0) {
            throw new ApiException(HttpStatus.CONFLICT, "has_live_jobs", "Reassign the specialist's current jobs first");
        }
        repo.updateSpecialist(partner, id, req.name().strip(), req.active(), req.available(),
                blankToNull(req.phone()), blankToNull(req.specialtyRu()), blankToNull(req.specialtyKk()),
                blankToNull(req.specialtyEn()), req.experienceYears());
        return repo.specialistOf(partner, id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found"));
    }
}
