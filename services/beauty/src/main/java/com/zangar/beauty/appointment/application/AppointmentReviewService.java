package com.zangar.beauty.appointment.application;

import com.zangar.beauty.appointment.domain.ReviewInput;
import com.zangar.beauty.appointment.domain.ReviewView;
import com.zangar.beauty.appointment.infrastructure.ReviewRepository;
import com.zangar.beauty.operators.application.ControlAuditLog;
import com.zangar.beauty.web.ApiException;
import com.zangar.beauty.web.PageQuery;
import com.zangar.beauty.web.PageResult;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Reviews of completed visits: written by the consumer, moderated by Control, read per audience. */
@Service
public class AppointmentReviewService {
    private final ReviewRepository reviews;
    private final ClientAppointmentService appointments;

    private final ControlAuditLog audit;

    AppointmentReviewService(ReviewRepository reviews, ClientAppointmentService appointments, ControlAuditLog audit) {
        this.audit = audit;
        this.reviews = reviews;
        this.appointments = appointments;
    }

    @Transactional
    public ReviewView createReview(String consumer, UUID id, ReviewInput input) {
        appointments.requireCompleted(consumer, id);
        if (reviews.insert(UUID.randomUUID(), id, consumer, input) == 0) {
            throw new ApiException(HttpStatus.CONFLICT, "review_exists", "A review already exists for this appointment");
        }
        return consumerReview(consumer, id);
    }

    @Transactional(readOnly = true)
    public ReviewView consumerReview(String consumer, UUID appointmentId) {
        return reviews.findForConsumer(consumer, appointmentId).orElseThrow(AppointmentReviewService::notFound);
    }

    @Transactional(readOnly = true)
    public ReviewView partnerReview(UUID partnerId, UUID appointmentId) {
        return reviews.findForPartner(partnerId, appointmentId).orElseThrow(AppointmentReviewService::notFound);
    }

    @Transactional(readOnly = true)
    public List<ReviewView> partnerReviews(UUID partnerId, Boolean published) {
        return reviews.listForPartner(partnerId, published);
    }

    @Transactional(readOnly = true)
    public List<ReviewView> proReviews(UUID specialistId) {
        return reviews.listForSpecialist(specialistId);
    }

    @Transactional(readOnly = true)
    public PageResult<ReviewView> controlReviews(Boolean published, String city, PageQuery page) {
        return page.result(reviews.count(published, city), reviews.listAll(published, city, page.size(), page.offset()));
    }

    /** Idempotent: an unchanged state writes no audit row. */
    @Transactional
    public ReviewView setReviewPublished(Jwt actor, UUID reviewId, boolean published) {
        boolean current = reviews.lockPublished(reviewId).orElseThrow(AppointmentReviewService::notFound);
        if (current != published) {
            reviews.setPublished(reviewId, published);
            audit.record(actor, published ? "review.published" : "review.unpublished", "review", reviewId,
                    Map.of("published", current), Map.of("published", published), null);
        }
        return reviews.findById(reviewId).orElseThrow(AppointmentReviewService::notFound);
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "review_not_found", "Review not found");
    }
}
