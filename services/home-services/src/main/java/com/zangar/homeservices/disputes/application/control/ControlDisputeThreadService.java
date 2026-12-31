package com.zangar.homeservices.disputes.application.control;

import com.zangar.homeservices.shared.ControlEventLog;
import com.zangar.homeservices.booking.application.BookingRecords;
import com.zangar.homeservices.booking.application.Dtos.PhotoViewUrl;
import com.zangar.homeservices.booking.application.Dtos.ThreadMessageInput;
import com.zangar.homeservices.booking.application.Dtos.ThreadMessageView;
import com.zangar.homeservices.disputes.application.DisputeThreads.PostedMessage;
import com.zangar.homeservices.disputes.application.DisputeThreads;
import com.zangar.homeservices.disputes.application.DisputeViews.*;
import com.zangar.homeservices.disputes.infrastructure.DisputeRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Control's legacy dispute list, direct resolution and thread participation. */
@Service
public class ControlDisputeThreadService {
    private final DisputeRepository repo;
    private final DisputeThreads threads;
    private final BookingRecords bookings;
    private final ControlEventLog audit;

    ControlDisputeThreadService(DisputeRepository repo, DisputeThreads threads, BookingRecords bookings, ControlEventLog audit) {
        this.audit = audit;
        this.repo = repo;
        this.threads = threads;
        this.bookings = bookings;
    }

    public List<ControlDisputeView> controlDisputes() { return repo.controlDisputes(); }

    /** The direct endpoint: the decision also goes to the operator audit log, which {@code decide} writes itself. */
    @Transactional
    public DisputeView resolveDirectly(Jwt actor, UUID disputeId, ResolveDispute req) {
        DisputeView decided = resolveDispute(actor.getSubject(), disputeId, req);
        audit.record(actor, "dispute." + req.outcome(), disputeId);
        return decided;
    }

    @Transactional
    public DisputeView resolveDispute(String actor, UUID disputeId, ResolveDispute req) {
        DisputeView d = repo.dispute(disputeId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "dispute_not_found", "Dispute not found"));
        if (!repo.resolveDispute(disputeId, req.outcome(), req.resolution().strip(), actor)) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The dispute is already decided");
        }
        bookings.addEvent(d.bookingId(), "control", actor, "dispute_" + req.outcome(), "completed", "completed", null);
        return repo.dispute(disputeId).orElseThrow();
    }

    public List<ThreadMessageView> controlDisputeMessages(UUID disputeId) {
        threads.anyDispute(disputeId);
        return threads.messages(disputeId);
    }

    public PhotoViewUrl controlDisputePhotoUrl(UUID disputeId, UUID photoId) {
        threads.anyDispute(disputeId);
        return threads.photoUrl(disputeId, photoId);
    }

    @Transactional
    public PostedMessage postDisputeMessage(String actor, UUID disputeId, ThreadMessageInput req) {
        return threads.post(actor, "control", disputeId, threads.anyDispute(disputeId), req);
    }
}
