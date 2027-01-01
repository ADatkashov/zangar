package com.zangar.homeservices.specialists.application.pro;

import java.util.List;
import com.zangar.homeservices.specialists.application.TimeOffBook;
import com.zangar.homeservices.specialists.application.SpecialistDtos.TimeOffInput;
import com.zangar.homeservices.specialists.application.SpecialistDtos.TimeOff;
import com.zangar.homeservices.account.domain.IdentityAdminClient;
import com.zangar.homeservices.specialists.application.SpecialistAccess;
import com.zangar.homeservices.specialists.application.SpecialistDtos.AvailabilityInput;
import com.zangar.homeservices.specialists.application.SpecialistDtos.ProMeView;
import com.zangar.homeservices.specialists.application.SpecialistDtos.ProSchedule;
import com.zangar.homeservices.specialists.application.SpecialistDtos.SpecialistView;
import com.zangar.homeservices.specialists.infrastructure.ScheduleRepository;
import com.zangar.homeservices.specialists.infrastructure.SpecialistRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/** The calling specialist's own account: profile, invitation, availability and the employer's hours. */
@Service
public class ProSpecialistService {
    private final SpecialistRepository repo;
    private final ScheduleRepository schedules;
    private final SpecialistAccess access;
    private final TimeOffBook timeOff;
    private final Clock clock;
    private final IdentityAdminClient identities;
    private final TransactionTemplate tx;

    ProSpecialistService(SpecialistRepository repo, ScheduleRepository schedules, SpecialistAccess access, Clock clock,
                         IdentityAdminClient identities, PlatformTransactionManager transactions, TimeOffBook timeOff) {
        this.timeOff = timeOff;
        this.repo = repo;
        this.schedules = schedules;
        this.access = access;
        this.clock = clock;
        this.identities = identities;
        this.tx = new TransactionTemplate(transactions);
    }

    /**
     * B13 acceptance, called by the Pro app right after sign-in: the token subject's verified phone
     * (read from Identity, never from the request) auto-links the single outstanding invite for that
     * number. Already-linked subjects get their profile back idempotently; deactivation loses only
     * this company's access — the Pro account itself keeps working.
     * Identity is asked before the transaction starts: waiting on it must not hold a pooled database connection.
     */
    public ProMeView acceptInvite(String subject) {
        if (access.linked(subject).isPresent()) {
            return proMe(subject);
        }
        String phone = identities.verifiedPhone(subject)
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "invite_phone_not_verified", "No verified phone on this account"));
        return tx.execute(status -> link(subject, phone));
    }

    private ProMeView link(String subject, String phone) {
        if (access.linked(subject).isPresent()) { // linked while Identity answered
            return proMe(subject);
        }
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

    public List<TimeOff> timeOff(String subject) { return timeOff.list(access.specialist(subject)); }

    @Transactional
    public TimeOff addTimeOff(String subject, TimeOffInput in) { return timeOff.add(access.specialist(subject), in); }

    @Transactional
    public void removeTimeOff(String subject, UUID id) { timeOff.remove(access.specialist(subject), id); }

    /** The calling specialist's profile: company name and rating are resolved server-side, never client-chosen. */
    public ProMeView proMe(String subject) {
        SpecialistView me = access.require(subject);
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
    public ProSchedule proSchedule(String subject) {
        UUID specialist = access.specialist(subject);
        return new ProSchedule(schedules.schedule(repo.partnerOfSpecialist(specialist)), schedules.specialistSchedule(specialist));
    }
}
