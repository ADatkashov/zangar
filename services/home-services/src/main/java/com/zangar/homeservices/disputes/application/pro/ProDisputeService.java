package com.zangar.homeservices.disputes.application.pro;

import com.zangar.homeservices.booking.application.Dtos.ThreadMessageInput;
import com.zangar.homeservices.booking.application.Dtos.ThreadMessageView;
import com.zangar.homeservices.disputes.application.DisputeThreads.PostedMessage;
import com.zangar.homeservices.disputes.application.DisputeThreads;
import com.zangar.homeservices.disputes.application.DisputeViews.*;
import com.zangar.homeservices.disputes.infrastructure.DisputeRepository;
import com.zangar.homeservices.specialists.application.SpecialistAccess;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The specialist's side of disputes on their own jobs. */
@Service
public class ProDisputeService {
    private final DisputeRepository repo;
    private final DisputeThreads threads;
    private final SpecialistAccess specialists;

    ProDisputeService(DisputeRepository repo, DisputeThreads threads, SpecialistAccess specialists) {
        this.repo = repo;
        this.threads = threads;
        this.specialists = specialists;
    }

    public List<ProDisputeView> proDisputes(String subject) { return repo.proDisputesOf(specialists.specialist(subject)); }

    public List<ThreadMessageView> proDisputeMessages(String subject, UUID disputeId) {
        repo.disputeForSpecialist(specialists.specialist(subject), disputeId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "dispute_not_found", "Dispute not found"));
        return threads.messages(disputeId);
    }

    /** The specialist on the disputed job joins the thread as a participant; deciding stays with Control. */
    @Transactional
    public PostedMessage proPostDisputeMessage(String subject, UUID disputeId, ThreadMessageInput req) {
        var d = repo.disputeForSpecialist(specialists.specialist(subject), disputeId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "dispute_not_found", "Dispute not found"));
        return threads.post(subject, "pro", disputeId, d, req);
    }
}
