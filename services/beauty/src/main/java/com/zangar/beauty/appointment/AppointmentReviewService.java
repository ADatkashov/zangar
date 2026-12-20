package com.zangar.beauty.appointment;

import com.zangar.beauty.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AppointmentReviewService {
    private final JdbcClient jdbc;
    private final AppointmentService appointments;

    public AppointmentReviewService(JdbcClient jdbc, AppointmentService appointments) {
        this.jdbc = jdbc;
        this.appointments = appointments;
    }

    public record ReviewInput(Integer rating, Boolean punctual, Boolean quality, Boolean tidy, String comment) {}

    @Transactional
    public ReviewViews.ReviewView createReview(String consumer, UUID id, ReviewInput input) {
        appointments.requireCompleted(consumer, id);
        UUID reviewId = UUID.randomUUID();
        int inserted = jdbc.sql("""
                        INSERT INTO review (id, appointment_id, consumer_subject, rating, punctual, quality, tidy, comment)
                        VALUES (:id, :appointment, :consumer, :rating, :punctual, :quality, :tidy, :comment)
                        ON CONFLICT (appointment_id) DO NOTHING
                        """)
                .param("id", reviewId)
                .param("appointment", id)
                .param("consumer", consumer)
                .param("rating", input.rating())
                .param("punctual", input.punctual())
                .param("quality", input.quality())
                .param("tidy", input.tidy())
                .param("comment", AppointmentService.blankToNull(input.comment()))
                .update();
        if (inserted == 0) {
            throw new ApiException(HttpStatus.CONFLICT, "review_exists", "A review already exists for this appointment");
        }
        return consumerReview(consumer, id);
    }

    @Transactional(readOnly = true)
    public ReviewViews.ReviewView consumerReview(String consumer, UUID appointmentId) {
        return jdbc.sql("SELECT " + ReviewViews.COLUMNS + " " + ReviewViews.FROM
                        + "WHERE a.id = :appointment AND r.consumer_subject = :consumer")
                .param("appointment", appointmentId)
                .param("consumer", consumer)
                .query((rs, i) -> ReviewViews.map(rs))
                .optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "review_not_found", "Review not found"));
    }

    @Transactional(readOnly = true)
    public ReviewViews.ReviewView partnerReview(UUID partnerId, UUID appointmentId) {
        return jdbc.sql("SELECT " + ReviewViews.COLUMNS + " " + ReviewViews.FROM
                        + "WHERE a.id = :appointment AND a.partner_id = :partner")
                .param("appointment", appointmentId)
                .param("partner", partnerId)
                .query((rs, i) -> ReviewViews.map(rs))
                .optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "review_not_found", "Review not found"));
    }

    @Transactional(readOnly = true)
    public List<ReviewViews.ReviewView> partnerReviews(UUID partnerId, Boolean published) {
        return jdbc.sql("SELECT " + ReviewViews.COLUMNS + " " + ReviewViews.FROM + """
                        WHERE a.partner_id = :partner
                          AND (CAST(:published AS boolean) IS NULL OR r.published = :published)
                        ORDER BY r.created_at DESC, r.id LIMIT 200
                        """)
                .param("partner", partnerId)
                .param("published", published)
                .query((rs, i) -> ReviewViews.map(rs))
                .list();
    }

    @Transactional(readOnly = true)
    public List<ReviewViews.ReviewView> proReviews(UUID specialistId) {
        return jdbc.sql("SELECT " + ReviewViews.COLUMNS + " " + ReviewViews.FROM + """
                        WHERE a.specialist_id = :specialist
                        ORDER BY r.created_at DESC, r.id LIMIT 200
                        """)
                .param("specialist", specialistId)
                .query((rs, i) -> ReviewViews.map(rs))
                .list();
    }

    @Transactional(readOnly = true)
    public List<ReviewViews.ReviewView> controlReviews(Boolean published) {
        return jdbc.sql("SELECT " + ReviewViews.COLUMNS + " " + ReviewViews.FROM + """
                        WHERE CAST(:published AS boolean) IS NULL OR r.published = :published
                        ORDER BY r.created_at DESC, r.id LIMIT 200
                        """)
                .param("published", published)
                .query((rs, i) -> ReviewViews.map(rs))
                .list();
    }

    @Transactional
    public ReviewViews.ReviewView setReviewPublished(UUID reviewId, boolean published) {
        int updated = jdbc.sql("""
                        UPDATE review
                        SET published = :published,
                            published_at = CASE
                                WHEN :published AND NOT published THEN current_timestamp
                                WHEN NOT :published THEN NULL
                                ELSE published_at
                            END
                        WHERE id = :id
                        """)
                .param("published", published)
                .param("id", reviewId)
                .update();
        if (updated == 0) {
            throw new ApiException(HttpStatus.NOT_FOUND, "review_not_found", "Review not found");
        }
        return jdbc.sql("SELECT " + ReviewViews.COLUMNS + " " + ReviewViews.FROM + "WHERE r.id = :id")
                .param("id", reviewId)
                .query((rs, i) -> ReviewViews.map(rs))
                .optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "review_not_found", "Review not found"));
    }
}
