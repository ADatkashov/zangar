package com.zangar.homeservices.reviews.infrastructure;

import com.zangar.homeservices.reviews.application.ReviewModerationDtos.*;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Control's moderation reads and the publication flag with its history. */
@Repository
public class ReviewModerationRepository {
    private final JdbcClient jdbc;

    ReviewModerationRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public ReviewSummary summary() {
        return jdbc.sql("""
                SELECT count(*), round(avg(rating), 1), count(*) FILTER (WHERE rating >= 4),
                       count(*) FILTER (WHERE rating = 3), count(*) FILTER (WHERE rating <= 2)
                FROM review
                """).query((rs, i) -> new ReviewSummary(rs.getLong(1), rs.getBigDecimal(2),
                        rs.getLong(3), rs.getLong(4), rs.getLong(5))).single();
    }

    public List<ControlReview> list(Boolean published, Integer rating, String q, java.time.OffsetDateTime from,
                                    java.time.OffsetDateTime to, UUID offerId, UUID specialistId, UUID partnerId,
                                    int limit, int offset, String state) {
        return jdbc.sql("""
                SELECT r.id, r.booking_id, b.order_number, o.title, p.name, r.rating, r.comment,
                       r.punctual, r.quality, r.tidy, r.published, r.created_at,
                       CASE WHEN r.published THEN 'published'
                            WHEN EXISTS (SELECT 1 FROM review_moderation_event e WHERE e.review_id = r.id) THEN 'hidden'
                            ELSE 'pending' END AS state,
                       (SELECT s.name FROM specialist s WHERE s.id = b.specialist_id)
                FROM review r
                JOIN booking_request b ON b.id = r.booking_id
                JOIN service_offer o ON o.id = b.offer_id
                JOIN partner p ON p.id = o.partner_id
                WHERE (CAST(:published AS boolean) IS NULL OR r.published = :published)
                  AND (CAST(:state AS text) IS NULL
                       OR (:state = 'published' AND r.published)
                       OR (:state = 'hidden' AND NOT r.published
                           AND EXISTS (SELECT 1 FROM review_moderation_event e WHERE e.review_id = r.id))
                       OR (:state = 'pending' AND NOT r.published
                           AND NOT EXISTS (SELECT 1 FROM review_moderation_event e WHERE e.review_id = r.id)))
                  AND (CAST(:rating AS integer) IS NULL OR r.rating = :rating)
                  AND (CAST(:from AS timestamptz) IS NULL OR r.created_at >= :from)
                  AND (CAST(:to AS timestamptz) IS NULL OR r.created_at < :to)
                  AND (CAST(:offer AS uuid) IS NULL OR b.offer_id = :offer)
                  AND (CAST(:spec AS uuid) IS NULL OR b.specialist_id = :spec)
                  AND (CAST(:partner AS uuid) IS NULL OR o.partner_id = :partner)
                  AND (:q = '' OR strpos(lower(concat_ws(' ', r.comment, b.order_number, o.title, p.name)), lower(:q)) > 0)
                ORDER BY r.created_at DESC, r.id DESC
                LIMIT :limit OFFSET :offset
                """)
                .param("published", published).param("state", state).param("rating", rating).param("q", q.strip())
                .param("from", from).param("to", to).param("offer", offerId).param("spec", specialistId)
                .param("partner", partnerId)
                .param("limit", limit).param("offset", offset)
                .query((rs, i) -> new ControlReview(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class),
                        rs.getString(3), rs.getString(4), rs.getString(5), rs.getInt(6), rs.getString(7),
                        rs.getBoolean(8), rs.getBoolean(9), rs.getBoolean(10), rs.getBoolean(11),
                        rs.getObject(12, java.time.OffsetDateTime.class).toString(), rs.getString(13), rs.getString(14)))
                .list();
    }

    public Optional<ControlReviewDetail> detail(UUID id) {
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
                       b.status, b.slot_start, b.street, b.apartment,
                       (SELECT s.name FROM specialist s WHERE s.id = b.specialist_id) AS specialist_name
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
                        rs.getObject(14, java.time.OffsetDateTime.class).toString(), rs.getString(15), rs.getString(16), history, photos, rs.getString("specialist_name")))
                .optional();
    }

    public Optional<Boolean> lockPublished(UUID id) {
        return jdbc.sql("SELECT published FROM review WHERE id = :id FOR UPDATE")
                .param("id", id).query(Boolean.class).optional();
    }

    public void setPublished(UUID id, boolean published, String actor, String reason) {
            jdbc.sql("UPDATE review SET published = :published WHERE id = :id")
                    .param("published", published).param("id", id).update();
            jdbc.sql("""
                    INSERT INTO review_moderation_event (review_id, actor_subject, published, reason)
                    VALUES (:id, :actor, :published, nullif(btrim(CAST(:reason AS text)), ''))
                    """).param("id", id).param("actor", actor).param("published", published)
                    .param("reason", reason).update();
    }
}
