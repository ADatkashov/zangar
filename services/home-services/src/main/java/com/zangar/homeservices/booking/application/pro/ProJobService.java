package com.zangar.homeservices.booking.application.pro;

import com.zangar.homeservices.booking.application.BookingAccess;
import com.zangar.homeservices.booking.application.BookingTransitions;
import com.zangar.homeservices.booking.application.Dtos.*;
import com.zangar.homeservices.booking.domain.BookingLifecycle;
import com.zangar.homeservices.booking.domain.BookingScope;
import com.zangar.homeservices.booking.domain.OpenEstimates;
import com.zangar.homeservices.booking.infrastructure.BookingRepository;
import com.zangar.homeservices.specialists.application.SpecialistAccess;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The specialist's jobs; the scope is the specialist row linked to the token subject. */
@Service
public class ProJobService {
    private final BookingRepository repo;
    private final SpecialistAccess specialists;
    private final BookingTransitions transitions;
    private final OpenEstimates estimates;

    ProJobService(BookingRepository repo, SpecialistAccess specialists, BookingTransitions transitions, OpenEstimates estimates) {
        this.repo = repo;
        this.specialists = specialists;
        this.transitions = transitions;
        this.estimates = estimates;
    }

    public List<ProJobView> proJobs(String subject) { return repo.proJobs(specialists.specialist(subject)); }

    /** Specialist declines an assignment (ref 23): the reason/comment rides on the audit event
     * detail exactly like the partner decline (B3): "reason" or "reason: comment". */
    @Transactional
    public ProJobView proDecline(String subject, UUID id, ProDeclineRequest in) {
        String detail = in == null ? null : BookingLifecycle.declineDetail(in.reason(), in.comment());
        return proAct(subject, id, "decline", detail);
    }

    /** accept | decline | depart | arrive | start | complete. Unknown actions never reach here (fixed routes). */
    @Transactional
    public ProJobView proAct(String subject, UUID id, String action) {
        return proAct(subject, id, action, null);
    }

    private ProJobView proAct(String subject, UUID id, String action, String declineDetail) {
        UUID sp = specialists.specialist(subject);
        var scope = BookingScope.ofSpecialist(sp);
        switch (action) {
            case "accept" -> transitions.move(scope, id, "pro", subject, action, Set.of("assigned"), "accepted", BookingLifecycle.KEEP, "The job cannot be accepted now");
            case "depart" -> transitions.move(scope, id, "pro", subject, action, Set.of("accepted"), "en_route", BookingLifecycle.KEEP, "Accept the job first");
            case "arrive" -> transitions.move(scope, id, "pro", subject, action, Set.of("en_route"), "arrived", BookingLifecycle.KEEP, "Start the trip first");
            case "start" -> transitions.move(scope, id, "pro", subject, action, Set.of("arrived"), "in_progress", BookingLifecycle.KEEP, "Arrive first");
            case "complete" -> {
                repo.lockBooking(id);
                // only for a job of this specialist in progress: anything else keeps its own answer below
                var job = repo.proJob(sp, id);
                if (job.isPresent() && estimates.hasOpenEstimate(id)) {
                    throw new ApiException(HttpStatus.CONFLICT, "estimate_pending", "The customer has not decided on the proposed price yet");
                }
                if (job.isPresent() && "in_progress".equals(job.get().status()) && estimates.awaitsEstimate(id)) {
                    throw new ApiException(HttpStatus.CONFLICT, "estimate_required", "The customer has to approve an estimate before the job is completed");
                }
                transitions.move(scope, id, "pro", subject, action, Set.of("in_progress"), "completed", BookingLifecycle.KEEP, "The work has not started");
            }
            case "decline" -> {
                ProJobView before = repo.proJob(sp, id).orElseThrow(BookingAccess::notFound);
                transitions.move(scope, id, "pro", subject, action, Set.of("assigned", "accepted"), "confirmed", BookingLifecycle.CLEAR, "The job can no longer be declined", declineDetail);
                // the job left this specialist: report what it became for them, not a lookup that is now out of scope
                return new ProJobView(before.id(), "declined", before.serviceTitle(), before.slot(), before.street(), before.apartment(), before.note(), before.version() + 1,
                        before.orderNumber(), before.urgent(), before.materialsNeeded(), before.problemPhotoCount(), before.latitude(), before.longitude(), before.cancelReasonCategory(), before.customerName(), before.slotEnd(), before.startedAt(), before.acceptedAt(), before.enRouteAt(), before.arrivedAt(),
                        before.agreedAmountTenge(), before.paidTenge(), before.paidAt());
            }
            default -> throw new IllegalArgumentException(action);
        }
        return repo.proJob(sp, id).orElseThrow();
    }
}
