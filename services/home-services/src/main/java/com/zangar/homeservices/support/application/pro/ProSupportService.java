package com.zangar.homeservices.support.application.pro;

import com.zangar.homeservices.booking.application.Dtos.ThreadMessageInput;
import com.zangar.homeservices.booking.application.Dtos.ThreadMessageView;
import com.zangar.homeservices.support.application.SupportModels.SupportInput;
import com.zangar.homeservices.support.application.SupportModels.SupportView;
import com.zangar.homeservices.support.application.SupportRequestService;
import com.zangar.homeservices.support.application.SupportRequestService.Posted;
import com.zangar.homeservices.support.application.SupportRequestService.Result;
import com.zangar.homeservices.support.infrastructure.ProSupportRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** A specialist's own support requests and the requests raised from a job. */
@Service
public class ProSupportService {
    private final SupportRequestService requests;
    private final ProSupportRepository specialists;
    private final Clock clock;

    ProSupportService(SupportRequestService requests, ProSupportRepository specialists, Clock clock) {
        this.requests = requests;
        this.specialists = specialists;
        this.clock = clock;
    }

    /** A specialist's own request: the attached booking must be one of their jobs. */
    @Transactional
    public Result createPro(String owner, UUID id, SupportInput in) {
        requirePro(owner);
        return requests.createInternal(owner, id, in, true);
    }

    /** The linked, active specialist of a subject; unlinked and deactivated specialists are refused like elsewhere. */
    private UUID requirePro(String subject) {
        var row = specialists.specialist(subject);
        if (row.isEmpty()) throw new ApiException(HttpStatus.FORBIDDEN, "not_a_specialist", "No specialist account is linked");
        if (!row.get().getValue()) throw new ApiException(HttpStatus.FORBIDDEN, "specialist_deactivated", "The specialist account was deactivated by the company");
        return row.get().getKey();
    }

    public List<SupportView> proMine(String owner) {
        requirePro(owner);
        return requests.mine(owner);
    }

    public SupportView proRequest(String owner, UUID id) {
        requirePro(owner);
        return requests.own(owner, id);
    }

    public List<ThreadMessageView> proMessages(String owner, UUID id) {
        requirePro(owner);
        return requests.messages(owner, id);
    }

    public Posted proPostMessage(String owner, UUID id, ThreadMessageInput in) {
        requirePro(owner);
        return requests.postMessage(owner, "pro", id, in);
    }

    /**
     * The specialist asks the company (via a support request on this job plus an audit event) to move the visit.
     * Only for the pre-visit states, mirroring rescheduling elsewhere; the slot must be in the future booking window.
     * The company decides through the normal reschedule endpoints; this only records the request.
     */
    @Transactional
    public SupportView proRescheduleRequest(String owner, UUID bookingId, OffsetDateTime requestedSlot, String note) {
        UUID sp = requirePro(owner);
        String status = proJobStatus(sp, bookingId);
        if (!Set.of("assigned", "accepted").contains(status)) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "A reschedule can be requested only before departure");
        }
        java.time.Instant when = requestedSlot.toInstant();
        java.time.Instant now = clock.instant();
        if (!when.isAfter(now) || when.isAfter(now.plus(Duration.ofDays(60)))) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_slot", "The requested time must be in the future booking window");
        }
        String reason = note == null ? "" : note.strip();
        String message = "RESCHEDULE_REQUESTED " + requestedSlot + (reason.isEmpty() ? "" : " Reason: " + reason);
        var sent = requests.unanswered(owner, bookingId, message);
        if (sent.isPresent()) return sent.get();
        SupportView created = requests.createInternal(owner, UUID.randomUUID(), new SupportInput("order", bookingId, message, null), true).view();
        specialists.recordRescheduleRequest(bookingId, owner, status, requestedSlot.toString());
        return created;
    }

    /** The specialist reports a problem on site the same auditable way; the company sees it in the support queue. */
    @Transactional
    public SupportView proProblemReport(String owner, UUID bookingId, String reason, String comment) {
        UUID sp = requirePro(owner);
        String status = proJobStatus(sp, bookingId);
        if (!Set.of("assigned", "accepted", "en_route", "arrived", "in_progress").contains(status)) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "A problem can be reported only while the job is active");
        }
        String message = "PROBLEM_REPORTED reason=" + reason + " " + comment.strip();
        var sent = requests.unanswered(owner, bookingId, message);
        if (sent.isPresent()) return sent.get();
        SupportView created = requests.createInternal(owner, UUID.randomUUID(), new SupportInput("order", bookingId, message, null), true).view();
        specialists.recordProblemReport(bookingId, owner, status, reason);
        return created;
    }

    /** The job's status when it belongs to the specialist; somebody else's job is indistinguishable from a missing one. */
    private String proJobStatus(UUID specialistId, UUID bookingId) {
        return specialists.lockJobStatus(specialistId, bookingId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "booking_not_found", "Order not found"));
    }
}
