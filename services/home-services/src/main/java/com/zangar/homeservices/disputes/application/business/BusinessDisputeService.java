package com.zangar.homeservices.disputes.application.business;

import com.zangar.homeservices.booking.application.BookingAccess;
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
import com.zangar.homeservices.partners.application.PartnerAccess;
import com.zangar.homeservices.partners.domain.Permission;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The company's side of its disputes; deciding stays with Control. */
@Service
public class BusinessDisputeService {
    private final DisputeRepository repo;
    private final DisputeThreads threads;
    private final BookingAccess access;
    private final PartnerAccess partners;

    BusinessDisputeService(DisputeRepository repo, DisputeThreads threads, BookingAccess access, PartnerAccess partners) {
        this.repo = repo;
        this.threads = threads;
        this.access = access;
        this.partners = partners;
    }

    public List<DisputeView> partnerDisputes(String subject, UUID id) {
        partners.require(subject, Permission.DISPUTES_READ);
        access.readableBooking(subject, id);
        return repo.disputes(id);
    }

    private DisputeView ownPartnerDispute(String subject, UUID bookingId, UUID disputeId, Permission permission) {
        partners.require(subject, permission);
        access.readableBooking(subject, bookingId);
        return repo.dispute(disputeId).filter(d -> d.bookingId().equals(bookingId))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "dispute_not_found", "Dispute not found"));
    }

    /** The company on the disputed booking joins the thread as a participant; deciding stays with Control. */
    public List<ThreadMessageView> partnerDisputeMessages(String subject, UUID bookingId, UUID disputeId) {
        ownPartnerDispute(subject, bookingId, disputeId, Permission.DISPUTES_READ);
        return threads.messages(disputeId);
    }

    /** The company on the disputed booking joins the thread as `business`; deciding stays with Control. */
    @Transactional
    public PostedMessage partnerPostDisputeMessage(String subject, UUID bookingId, UUID disputeId, ThreadMessageInput req) {
        var d = ownPartnerDispute(subject, bookingId, disputeId, Permission.DISPUTES_WRITE);
        return threads.post(subject, "business", disputeId, d, req);
    }

    @Transactional
    public ThreadPhotoUpload partnerRequestDisputePhoto(String subject, UUID bookingId, UUID disputeId, RequestThreadPhoto req) {
        return threads.reservePhoto(subject, ownPartnerDispute(subject, bookingId, disputeId, Permission.DISPUTES_WRITE), disputeId, req);
    }

    @Transactional
    public ThreadPhotoView partnerConfirmDisputePhoto(String subject, UUID bookingId, UUID disputeId, UUID photoId) {
        ownPartnerDispute(subject, bookingId, disputeId, Permission.DISPUTES_WRITE);
        return threads.confirmPhoto(subject, disputeId, photoId);
    }

    public PhotoViewUrl partnerDisputePhotoUrl(String subject, UUID bookingId, UUID disputeId, UUID photoId) {
        ownPartnerDispute(subject, bookingId, disputeId, Permission.DISPUTES_READ);
        return threads.photoUrl(disputeId, photoId);
    }

    private static final Set<String> DISPUTE_STATUSES = Set.of("open", "resolved", "rejected", "cancelled");

    /** All disputes of the caller's partner bookings; an unknown status filter is a 400, never silently ignored. */
    public List<PartnerDisputeView> partnerDisputesAll(String subject, String status) {
        if (status != null && !DISPUTE_STATUSES.contains(status)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Request validation failed");
        }
        UUID partner = partners.require(subject, Permission.DISPUTES_READ);
        return repo.partnerDisputesAll(partner, partners.readScope(subject), status);
    }
}
