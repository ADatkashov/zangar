package com.zangar.homeservices.reviews.api.client;

import com.zangar.homeservices.orders.application.OrdersService;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

/** The customer's own reviews across orders, newest first. Only the token subject's rows are ever read. */
@RestController
class MyReviewsController {
    private final JdbcClient jdbc;

    MyReviewsController(JdbcClient jdbc) { this.jdbc = jdbc; }

    record MyReview(UUID orderId, String orderNumber, String serviceTitle, String performerName, int rating, String comment,
                    String createdAt, String state, String reply) {}

    record MyReviews(List<MyReview> items) {}

    @GetMapping("/api/v1/me/reviews")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    MyReviews reviews(@AuthenticationPrincipal Jwt jwt) {
        return new MyReviews(jdbc.sql("""
                SELECT b.id, b.order_number, o.title, sp.name, r.rating, r.comment, r.created_at, r.published,
                       (SELECT body FROM review_reply rr WHERE rr.review_id = r.id ORDER BY rr.created_at DESC, rr.id DESC LIMIT 1)
                FROM review r
                JOIN booking_request b ON b.id = r.booking_id AND b.consumer_subject = r.consumer_subject
                JOIN service_offer o ON o.id = b.offer_id
                LEFT JOIN specialist sp ON sp.id = b.specialist_id
                WHERE r.consumer_subject = :s ORDER BY r.created_at DESC, r.id LIMIT 100""")
                .param("s", jwt.getSubject())
                .query((rs, n) -> new MyReview(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3),
                        rs.getString(4) == null ? null : OrdersService.publicName(rs.getString(4)), rs.getInt(5), rs.getString(6),
                        rs.getObject(7, OffsetDateTime.class).toInstant().toString(), rs.getBoolean(8) ? "published" : "unpublished",
                        rs.getString(9))).list());
    }
}
