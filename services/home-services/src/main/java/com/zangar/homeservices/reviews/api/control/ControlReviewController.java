package com.zangar.homeservices.reviews.api.control;

import com.zangar.homeservices.web.ApiException;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Control-only review moderation, separate from consumer catalog access. */
@RestController
class ControlReviewController {
    private final JdbcClient jdbc;

    ControlReviewController(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /**
     * One review for Control moderation. No consumer identity is exposed (the consumer
     * subject stays in Keycloak); order number, service and partner give the context.
     */
    record ControlReview(UUID id, UUID bookingId, String orderNumber, String serviceTitle, String partnerName,
                         int rating, String comment, boolean punctual, boolean quality, boolean tidy,
                         boolean published, String createdAt) {}

    record ReviewSummary(long total, BigDecimal average, long positive, long neutral, long negative) {}

    @GetMapping("/api/v1/control/reviews/summary")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional(readOnly = true)
    ReviewSummary reviewSummary() {
        return jdbc.sql("""
                SELECT count(*), round(avg(rating), 1), count(*) FILTER (WHERE rating >= 4),
                       count(*) FILTER (WHERE rating = 3), count(*) FILTER (WHERE rating <= 2)
                FROM review
                """).query((rs, i) -> new ReviewSummary(rs.getLong(1), rs.getBigDecimal(2),
                        rs.getLong(3), rs.getLong(4), rs.getLong(5))).single();
    }

    @GetMapping("/api/v1/control/reviews")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional(readOnly = true)
    List<ControlReview> controlReviews(@RequestParam(required = false) Boolean published,
                                       @RequestParam(required = false) Integer rating,
                                       @RequestParam(defaultValue = "") String q,
                                       @RequestParam(required = false) java.time.OffsetDateTime from,
                                       @RequestParam(required = false) java.time.OffsetDateTime to,
                                       @RequestParam(required = false) UUID offerId,
                                       @RequestParam(required = false) UUID specialistId,
                                       @RequestParam(defaultValue = "200") int limit,
                                       @RequestParam(defaultValue = "0") int offset) {
        if ((rating != null && (rating < 1 || rating > 5)) || q.length() > 120 || limit < 1 || limit > 200 || offset < 0) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid review filters");
        }
        return jdbc.sql("""
                SELECT r.id, r.booking_id, b.order_number, o.title, p.name, r.rating, r.comment,
                       r.punctual, r.quality, r.tidy, r.published, r.created_at
                FROM review r
                JOIN booking_request b ON b.id = r.booking_id
                JOIN service_offer o ON o.id = b.offer_id
                JOIN partner p ON p.id = o.partner_id
                WHERE (CAST(:published AS boolean) IS NULL OR r.published = :published)
                  AND (CAST(:rating AS integer) IS NULL OR r.rating = :rating)
                  AND (CAST(:from AS timestamptz) IS NULL OR r.created_at >= :from)
                  AND (CAST(:to AS timestamptz) IS NULL OR r.created_at < :to)
                  AND (CAST(:offer AS uuid) IS NULL OR b.offer_id = :offer)
                  AND (CAST(:spec AS uuid) IS NULL OR b.specialist_id = :spec)
                  AND (:q = '' OR strpos(lower(concat_ws(' ', r.comment, b.order_number, o.title, p.name)), lower(:q)) > 0)
                ORDER BY r.created_at DESC, r.id DESC
                LIMIT :limit OFFSET :offset
                """)
                .param("published", published).param("rating", rating).param("q", q.strip())
                .param("from", from).param("to", to).param("offer", offerId).param("spec", specialistId)
                .param("limit", limit).param("offset", offset)
                .query((rs, i) -> new ControlReview(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class),
                        rs.getString(3), rs.getString(4), rs.getString(5), rs.getInt(6), rs.getString(7),
                        rs.getBoolean(8), rs.getBoolean(9), rs.getBoolean(10), rs.getBoolean(11),
                        rs.getObject(12, java.time.OffsetDateTime.class).toString()))
                .list();
    }

    record ControlReviewPhoto(UUID id, long sizeBytes) {}
    record ModerationEvent(boolean published, String createdAt, String reason) {}

    /** Full review with its order context for Control (slot 078); still no consumer identity. */
    record ControlReviewDetail(UUID id, UUID bookingId, String orderNumber, String serviceTitle, String partnerName,
                               int rating, String comment, boolean punctual, boolean quality, boolean tidy,
                               boolean published, String createdAt, String orderStatus, String slot,
                               String street, String apartment, List<ModerationEvent> moderationHistory, List<ControlReviewPhoto> photos) {}

    @GetMapping("/api/v1/control/reviews/{id}")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional(readOnly = true, isolation = org.springframework.transaction.annotation.Isolation.REPEATABLE_READ)
    ControlReviewDetail controlReview(@PathVariable UUID id) {
        List<ControlReviewPhoto> photos = jdbc.sql("""
                SELECT id, size_bytes FROM review_photo
                WHERE review_id = :id AND status = 'uploaded' ORDER BY created_at, id
                """).param("id", id)
                .query((rs, i) -> new ControlReviewPhoto(rs.getObject(1, UUID.class), rs.getLong(2))).list();
        List<ModerationEvent> history = jdbc.sql("""
                SELECT published, created_at, reason FROM review_moderation_event
                WHERE review_id = :id ORDER BY id DESC LIMIT 20
                """).param("id", id)
                .query((rs, i) -> new ModerationEvent(rs.getBoolean(1), rs.getObject(2, java.time.OffsetDateTime.class).toString(), rs.getString(3)))
                .list();
        return jdbc.sql("""
                SELECT r.id, r.booking_id, b.order_number, o.title, p.name, r.rating, r.comment,
                       r.punctual, r.quality, r.tidy, r.published, r.created_at,
                       b.status, b.slot_start, b.street, b.apartment
                FROM review r
                JOIN booking_request b ON b.id = r.booking_id
                JOIN service_offer o ON o.id = b.offer_id
                JOIN partner p ON p.id = o.partner_id
                WHERE r.id = :id
                """)
                .param("id", id)
                .query((rs, i) -> new ControlReviewDetail(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class),
                        rs.getString(3), rs.getString(4), rs.getString(5), rs.getInt(6), rs.getString(7),
                        rs.getBoolean(8), rs.getBoolean(9), rs.getBoolean(10), rs.getBoolean(11),
                        rs.getObject(12, java.time.OffsetDateTime.class).toString(), rs.getString(13),
                        rs.getObject(14, java.time.OffsetDateTime.class).toString(), rs.getString(15), rs.getString(16), history, photos))
                .optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "review_not_found", "Review not found"));
    }

    record Publication(@NotNull Boolean published, @jakarta.validation.constraints.Size(max = 300) String reason) {}

    @PutMapping("/api/v1/control/reviews/{id}/publication")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    ResponseEntity<Void> publishReview(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
                                       @Valid @RequestBody Publication publication) {
        boolean previous = jdbc.sql("SELECT published FROM review WHERE id = :id FOR UPDATE")
                .param("id", id).query(Boolean.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "review_not_found", "Review not found"));
        if (previous != publication.published()) {
            jdbc.sql("UPDATE review SET published = :published WHERE id = :id")
                    .param("published", publication.published()).param("id", id).update();
            jdbc.sql("""
                    INSERT INTO review_moderation_event (review_id, actor_subject, published, reason)
                    VALUES (:id, :actor, :published, nullif(btrim(CAST(:reason AS text)), ''))
                    """).param("id", id).param("actor", jwt.getSubject()).param("published", publication.published())
                    .param("reason", publication.reason()).update();
        }
        return ResponseEntity.noContent().build();
    }
}
