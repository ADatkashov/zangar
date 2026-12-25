package com.zangar.homeservices.reviews.application.control;

import com.zangar.homeservices.reviews.application.ControlReviewDtos.*;
import com.zangar.homeservices.reviews.domain.ComplaintPolicy;
import com.zangar.homeservices.reviews.infrastructure.ReviewAnalyticsRepository;
import com.zangar.homeservices.reviews.infrastructure.ReviewComplaintRepository;
import com.zangar.homeservices.shared.ControlEventLog;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlQuery;
import java.time.Duration;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Review complaints, reply threads and rating analytics for Control. Consumer identity never leaves Keycloak. */
@Service
public class ControlReviewService {
    private final ReviewComplaintRepository complaints;
    private final ReviewAnalyticsRepository analytics;
    private final ControlEventLog audit;

    ControlReviewService(ReviewComplaintRepository complaints, ReviewAnalyticsRepository analytics, ControlEventLog audit) {
        this.complaints = complaints;
        this.analytics = analytics;
        this.audit = audit;
    }

    private static ApiException notFound(String code) {
        return new ApiException(HttpStatus.NOT_FOUND, code, "Not found");
    }

    @Transactional(readOnly = true)
    public ComplaintPage complaints(String status, String reason, String priority, String q, OffsetDateTime from, OffsetDateTime to,
                             int limit, int offset) {
        ControlQuery.page(limit, offset, 100);
        require(status, Set.of("new", "in_work", "resolved", "rejected"));
        require(reason, ComplaintPolicy.reasons());
        require(priority, Set.of("high", "medium", "low"));
        return complaints.page(status, reason, priority, ControlQuery.text(q), from, to, limit, offset);
    }

    private static void require(String value, Set<String> allowed) {
        if (value != null && !value.isEmpty() && !allowed.contains(value)) {
            throw ControlQuery.invalid("Unknown filter value");
        }
    }

    @Transactional
    public Complaint decide(Jwt actor, UUID id, ComplaintDecision in) {
        var cur = complaints.lock(id)
                .orElseThrow(() -> notFound("complaint_not_found"));
        String status = cur.status();
        String note = ControlQuery.blankToNull(in.resolution());
        boolean hide = Boolean.TRUE.equals(in.hideReview());
        if (hide && !"resolved".equals(in.decision())) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "hide_needs_resolution", "A review is hidden only when the complaint is resolved");
        }
        if (!status.equals(in.decision())) {
            if ("resolved".equals(status) || "rejected".equals(status)) {
                throw new ApiException(HttpStatus.CONFLICT, "complaint_decided", "The complaint is already decided");
            }
            if (!"in_work".equals(in.decision()) && note == null) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "resolution_required", "A decision needs a resolution text");
            }
            boolean decided = !"in_work".equals(in.decision());
            complaints.decide(id, in.decision(), note, decided, actor.getSubject());
            if (hide) {
                complaints.hide(actor.getSubject(), cur.reviewId(), String.format("complaint C-%06d", cur.seq()));
            }
            audit.record(actor, "review_complaint." + in.decision(), id);
        }
        return complaints.find(id);
    }

    @Transactional(readOnly = true)
    public List<Reply> replies(UUID reviewId) {
        requireReview(reviewId);
        return complaints.replies(reviewId);
    }

    @Transactional
    public Reply reply(Jwt actor, UUID reviewId, String body) {
        requireReview(reviewId);
        UUID id = UUID.randomUUID();
        complaints.insertReply(id, reviewId, actor.getSubject(), body.strip());
        audit.record(actor, "review.reply", id);
        return complaints.reply(id);
    }

    private void requireReview(UUID id) {
        if (!complaints.reviewExists(id)) {
            throw notFound("review_not_found");
        }
    }

    @Transactional(readOnly = true)
    public Analytics analytics(OffsetDateTime from, OffsetDateTime to, String city, UUID categoryId, int minReviews, int topLimit) {
        OffsetDateTime end = to == null ? OffsetDateTime.now() : to;
        OffsetDateTime start = from == null ? end.minusDays(30) : from;
        Duration span = Duration.between(start, end);
        if (span.isNegative() || span.isZero() || span.toDays() > 366 || minReviews < 1 || minReviews > 1000 || topLimit < 1 || topLimit > 20) {
            throw ControlQuery.invalid("Invalid analytics parameters");
        }
        return analytics.analytics(start, end, span, ControlQuery.blankToNull(city), categoryId, minReviews, topLimit);
    }
}
