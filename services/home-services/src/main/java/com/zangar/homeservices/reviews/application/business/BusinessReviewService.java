package com.zangar.homeservices.reviews.application.business;

import com.zangar.homeservices.booking.application.BookingAccess;
import com.zangar.homeservices.partners.application.PartnerAccess;
import com.zangar.homeservices.partners.domain.Permission;
import com.zangar.homeservices.reviews.application.ControlReviewDtos.Complaint;
import com.zangar.homeservices.reviews.application.ControlReviewDtos.ComplaintInput;
import com.zangar.homeservices.reviews.application.ReviewDtos.ReviewView;
import com.zangar.homeservices.reviews.application.ReviewReader;
import com.zangar.homeservices.reviews.domain.ComplaintPolicy;
import com.zangar.homeservices.reviews.infrastructure.ReviewComplaintRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.UUID;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** A company reads the reviews of its orders and may complain about one. */
@Service
public class BusinessReviewService {
    private final BookingAccess access;
    private final PartnerAccess partners;
    private final ReviewReader reader;
    private final ReviewComplaintRepository complaints;

    BusinessReviewService(BookingAccess access, PartnerAccess partners, ReviewReader reader, ReviewComplaintRepository complaints) {
        this.access = access;
        this.partners = partners;
        this.reader = reader;
        this.complaints = complaints;
    }

    public ReviewView review(String subject, UUID bookingId) {
        access.readableBooking(subject, bookingId);
        return reader.review(bookingId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "review_not_found", "No review yet"));
    }

    /** One open complaint per review, only for an order of the caller's own partner. */
    @Transactional
    public Complaint file(String subject, UUID reviewId, ComplaintInput in) {
        UUID partnerId = partners.require(subject, Permission.DISPUTES_WRITE);
        if (!complaints.reviewBelongsTo(reviewId, partnerId)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "review_not_found", "Not found");
        }
        UUID id = UUID.randomUUID();
        try {
            complaints.insert(id, reviewId, partnerId, subject, in.reason(), ComplaintPolicy.priority(in.reason()), in.comment());
        } catch (DuplicateKeyException open) {
            throw new ApiException(HttpStatus.CONFLICT, "complaint_open", "An open complaint already exists for this review");
        }
        return complaints.find(id);
    }
}
