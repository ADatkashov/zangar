package com.zangar.beauty.appointment.infrastructure;

import com.zangar.beauty.shared.Shards;
import com.zangar.beauty.appointment.domain.ListLimits;
import com.zangar.beauty.appointment.domain.ReviewInput;
import com.zangar.beauty.appointment.domain.ReviewView;
import com.zangar.beauty.web.Inputs;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Review storage; each read carries its own audience predicate. */
@Repository
public class ReviewRepository {
    private final Shards shards;
    private final JdbcClient jdbc;

    ReviewRepository(JdbcClient jdbc, Shards shards) {
        this.shards = shards;
        this.jdbc = jdbc;
    }

    public int insert(UUID reviewId, UUID appointmentId, String consumer, ReviewInput input) {
        return jdbc.sql("""
                        INSERT INTO review (id, appointment_id, consumer_subject, rating, punctual, quality, tidy, comment)
                        VALUES (:id, :appointment, :consumer, :rating, :punctual, :quality, :tidy, :comment)
                        ON CONFLICT (appointment_id) DO NOTHING
                        """)
                .param("id", reviewId)
                .param("appointment", appointmentId)
                .param("consumer", consumer)
                .param("rating", input.rating())
                .param("punctual", input.punctual())
                .param("quality", input.quality())
                .param("tidy", input.tidy())
                .param("comment", Inputs.blankToNull(input.comment()))
                .update();
    }

    public Optional<ReviewView> findForConsumer(String consumer, UUID appointmentId) {
        return jdbc.sql("SELECT " + ReviewRows.COLUMNS + " " + ReviewRows.FROM
                        + "WHERE a.id = :appointment AND r.consumer_subject = :consumer")
                .param("appointment", appointmentId)
                .param("consumer", consumer)
                .query((rs, i) -> ReviewRows.map(rs))
                .optional();
    }

    public Optional<ReviewView> findForPartner(UUID partnerId, UUID appointmentId) {
        return jdbc.sql("SELECT " + ReviewRows.COLUMNS + " " + ReviewRows.FROM
                        + "WHERE a.id = :appointment AND a.partner_id = :partner")
                .param("appointment", appointmentId)
                .param("partner", partnerId)
                .query((rs, i) -> ReviewRows.map(rs))
                .optional();
    }

    public List<ReviewView> listForPartner(UUID partnerId, Boolean published) {
        return jdbc.sql("SELECT " + ReviewRows.COLUMNS + " " + ReviewRows.FROM + """
                        WHERE a.partner_id = :partner
                          AND (CAST(:published AS boolean) IS NULL OR r.published = :published)
                        ORDER BY r.created_at DESC, r.id LIMIT :limit
                        """)
                .param("limit", ListLimits.MAX_ROWS)
                .param("partner", partnerId)
                .param("published", published)
                .query((rs, i) -> ReviewRows.map(rs))
                .list();
    }

    public List<ReviewView> listForSpecialist(UUID specialistId) {
        return jdbc.sql("SELECT " + ReviewRows.COLUMNS + " " + ReviewRows.FROM + """
                        WHERE a.specialist_id = :specialist
                        ORDER BY r.created_at DESC, r.id LIMIT :limit
                        """)
                .param("limit", ListLimits.MAX_ROWS)
                .param("specialist", specialistId)
                .query((rs, i) -> ReviewRows.map(rs))
                .list();
    }

    private static final String CONTROL_WHERE = """
            WHERE (CAST(:published AS boolean) IS NULL OR r.published = :published)
              AND (CAST(:city AS text) IS NULL OR a.city = :city)
              AND NOT coalesce(a.city_id = ANY(CAST(:elsewhere AS uuid[])), false)
            """;

    public long count(Boolean published, String city) {
        return jdbc.sql("SELECT count(*) " + ReviewRows.FROM + CONTROL_WHERE)
                .param("published", published)
                .param("city", city)
                .param("elsewhere", shards.elsewhere())
                .query(Long.class)
                .single();
    }

    public List<ReviewView> listAll(Boolean published, String city, int limit, long offset) {
        return jdbc.sql("SELECT " + ReviewRows.COLUMNS + " " + ReviewRows.FROM + CONTROL_WHERE
                        + "ORDER BY r.created_at DESC, r.id LIMIT :limit OFFSET :offset")
                .param("limit", limit)
                .param("offset", offset)
                .param("published", published)
                .param("city", city)
                .param("elsewhere", shards.elsewhere())
                .query((rs, i) -> ReviewRows.map(rs))
                .list();
    }

    /** The current publication state, locked until the transaction ends. */
    public Optional<Boolean> lockPublished(UUID reviewId) {
        return jdbc.sql("SELECT published FROM review WHERE id = :id FOR UPDATE")
                .param("id", reviewId)
                .query(Boolean.class)
                .optional();
    }

    public int setPublished(UUID reviewId, boolean published) {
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
        return updated;
    }

    public Optional<ReviewView> findById(UUID reviewId) {
        return jdbc.sql("SELECT " + ReviewRows.COLUMNS + " " + ReviewRows.FROM + "WHERE r.id = :id")
                .param("id", reviewId)
                .query((rs, i) -> ReviewRows.map(rs))
                .optional();
    }
}
