package com.zangar.homeservices.reviews.infrastructure;

import com.zangar.homeservices.reviews.application.ReviewDtos.*;
import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.specialists.domain.PublicName;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The {@code review} table as customers, companies and specialists read it. */
@Repository
public class ReviewRepository {
    private final JdbcClient jdbc;

    ReviewRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** Throws DuplicateKeyException when the booking already has a review. */
    public void insertReview(UUID id, UUID booking, String consumer, int rating, String comment, boolean punctual, boolean quality, boolean tidy) {
        jdbc.sql("""
                INSERT INTO review(id, booking_id, consumer_subject, rating, comment, punctual, quality, tidy)
                VALUES (:id, :b, :c, :r, :m, :p, :q, :t)""")
                .param("id", id).param("b", booking).param("c", consumer).param("r", rating).param("m", comment)
                .param("p", punctual).param("q", quality).param("t", tidy).update();
    }

    /** The review without its photos (the service adds them): they live in their own table and need their own authorisation. */
    public Optional<ReviewView> review(UUID booking) {
        return jdbc.sql("SELECT id, booking_id, rating, comment, created_at, punctual, quality, tidy, published FROM review WHERE booking_id = :b").param("b", booking)
                .query((rs, n) -> new ReviewView(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getInt(3), rs.getString(4),
                        WireTime.iso(rs.getObject(5, OffsetDateTime.class)), new ReviewCriteria(rs.getBoolean(6), rs.getBoolean(7), rs.getBoolean(8)),
                        rs.getBoolean(9), List.of())).optional();
    }

    /** The customer's own reviews across orders, newest first. */
    public List<MyReview> ofConsumer(String consumer) {
        return jdbc.sql("""
                SELECT b.id, b.order_number, o.title, sp.name, r.rating, r.comment, r.created_at, r.published,
                       (SELECT body FROM review_reply rr WHERE rr.review_id = r.id ORDER BY rr.created_at DESC, rr.id DESC LIMIT 1)
                FROM review r
                JOIN booking_request b ON b.id = r.booking_id AND b.consumer_subject = r.consumer_subject
                JOIN service_offer o ON o.id = b.offer_id
                LEFT JOIN specialist sp ON sp.id = b.specialist_id
                WHERE r.consumer_subject = :s ORDER BY r.created_at DESC, r.id LIMIT 100""")
                .param("s", consumer)
                .query((rs, n) -> new MyReview(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3),
                        rs.getString(4) == null ? null : PublicName.of(rs.getString(4)), rs.getInt(5), rs.getString(6),
                        rs.getObject(7, OffsetDateTime.class).toInstant().toString(), rs.getBoolean(8) ? "published" : "unpublished",
                        rs.getString(9))).list();
    }

    /** Reviews of the specialist's jobs (newest first). No consumer identity is exposed. */
    public List<ProReviewView> proReviews(UUID specialistId) {
        return jdbc.sql("""
                SELECT r.id, r.booking_id, b.order_number, o.title, b.slot_start, r.rating, r.comment,
                       r.punctual, r.quality, r.tidy, r.published, r.created_at
                FROM review r
                JOIN booking_request b ON b.id = r.booking_id
                JOIN service_offer o ON o.id = b.offer_id
                WHERE b.specialist_id = :s ORDER BY r.created_at DESC, r.id LIMIT 200""")
                .param("s", specialistId)
                .query((rs, n) -> new ProReviewView(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4),
                        WireTime.iso(rs.getObject(5, OffsetDateTime.class)), rs.getInt(6), rs.getString(7),
                        rs.getObject(8, Boolean.class), rs.getObject(9, Boolean.class), rs.getObject(10, Boolean.class),
                        rs.getBoolean(11), WireTime.iso(rs.getObject(12, OffsetDateTime.class)))).list();
    }
}
