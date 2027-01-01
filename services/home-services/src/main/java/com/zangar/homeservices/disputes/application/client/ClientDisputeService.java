package com.zangar.homeservices.disputes.application.client;

import com.zangar.homeservices.booking.application.BookingAccess;
import com.zangar.homeservices.booking.application.BookingRecords;
import com.zangar.homeservices.booking.application.Dtos.BookingView;
import com.zangar.homeservices.booking.application.Dtos.PhotoViewUrl;
import com.zangar.homeservices.booking.application.Dtos.RequestThreadPhoto;
import com.zangar.homeservices.booking.application.Dtos.ThreadMessageInput;
import com.zangar.homeservices.booking.application.Dtos.ThreadMessageView;
import com.zangar.homeservices.booking.application.Dtos.ThreadPhotoUpload;
import com.zangar.homeservices.booking.application.Dtos.ThreadPhotoView;
import com.zangar.homeservices.disputes.application.DisputeThreads.PostedMessage;
import com.zangar.homeservices.disputes.application.DisputeThreads;
import com.zangar.homeservices.disputes.application.DisputeViews.*;
import com.zangar.homeservices.disputes.infrastructure.DisputeRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import org.springframework.dao.DuplicateKeyException;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The customer's dispute: opening, withdrawing and taking part in the thread. */
@Service
public class ClientDisputeService {
    private final DisputeRepository repo;
    private final DisputeThreads threads;
    private final BookingRecords bookings;
    private final BookingAccess access;

    ClientDisputeService(DisputeRepository repo, DisputeThreads threads, BookingRecords bookings, BookingAccess access) {
        this.repo = repo;
        this.threads = threads;
        this.bookings = bookings;
        this.access = access;
    }

    public boolean hasOpenDispute(UUID booking) { return repo.hasOpenDispute(booking); }

    @Transactional
    public DisputeView openDispute(String consumer, UUID id, OpenDispute req) {
        bookings.lock(id); // before the status is read: the order must not be cancelled while the dispute is being written
        BookingView b = access.consumerBooking(consumer, id);
        if (!"completed".equals(b.status()) && !"in_progress".equals(b.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "A dispute can be opened for a job in progress or completed");
        }
        UUID did = UUID.randomUUID();
        try {
            repo.insertDispute(did, id, consumer, req.reason(), req.description().strip());
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "dispute_open", "This job already has an open dispute");
        }
        bookings.addEvent(id, "consumer", consumer, "dispute_opened", b.status(), b.status(), req.reason());
        return repo.dispute(did).orElseThrow();
    }

    public List<DisputeView> consumerDisputes(String consumer, UUID id) {
        access.consumerBooking(consumer, id);
        return repo.disputes(id);
    }

    private DisputeView ownDispute(String consumer, UUID bookingId, UUID disputeId) {
        access.consumerBooking(consumer, bookingId);
        return repo.dispute(disputeId).filter(d -> d.bookingId().equals(bookingId))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "dispute_not_found", "Dispute not found"));
    }

    public List<ThreadMessageView> consumerDisputeMessages(String consumer, UUID bookingId, UUID disputeId) {
        ownDispute(consumer, bookingId, disputeId);
        return threads.messages(disputeId);
    }

    @Transactional
    public PostedMessage postDisputeMessage(String consumer, UUID bookingId, UUID disputeId, ThreadMessageInput req) {
        return threads.post(consumer, "consumer", disputeId, ownDispute(consumer, bookingId, disputeId), req);
    }

    /** The consumer withdraws an open dispute; the order timeline records it and the thread freezes. */
    @Transactional
    public DisputeView cancelDispute(String consumer, UUID bookingId, UUID disputeId) {
        ownDispute(consumer, bookingId, disputeId);
        String status = access.consumerBooking(consumer, bookingId).status();
        if (!repo.cancelDispute(disputeId, consumer)) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "Only an open dispute can be cancelled");
        }
        bookings.addEvent(bookingId, "consumer", consumer, "dispute_cancelled", status, status, null);
        return threads.anyDispute(disputeId);
    }

    /** Reserves a thread photo against an open dispute; nothing is stored when no provider is configured (503). */
    @Transactional
    public ThreadPhotoUpload requestDisputePhoto(String consumer, UUID bookingId, UUID disputeId, RequestThreadPhoto req) {
        return threads.reservePhoto(consumer, ownDispute(consumer, bookingId, disputeId), disputeId, req);
    }

    /** Becomes `uploaded` only after storage holds an object of the announced size and image type. Idempotent. */
    public ThreadPhotoView confirmDisputePhoto(String consumer, UUID bookingId, UUID disputeId, UUID photoId) {
        ownDispute(consumer, bookingId, disputeId);
        return threads.confirmPhoto(consumer, disputeId, photoId);
    }

    /** Short-lived read URL of an uploaded photo of this dispute (own booking for the consumer, any for Control). */
    public PhotoViewUrl disputePhotoUrl(String consumer, UUID bookingId, UUID disputeId, UUID photoId) {
        ownDispute(consumer, bookingId, disputeId);
        return threads.photoUrl(disputeId, photoId);
    }
}
