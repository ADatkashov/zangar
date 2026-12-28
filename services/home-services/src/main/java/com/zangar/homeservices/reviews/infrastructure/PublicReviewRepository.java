package com.zangar.homeservices.reviews.infrastructure;

import com.zangar.homeservices.reviews.application.PublicReviewViews.PublicReview;
import com.zangar.homeservices.shared.WireTime;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Published reviews of completed orders, counted by the same rule as the public rating. */
@Repository
public class PublicReviewRepository {
    /** What the reviews are about: which record must be publicly visible and which order column points at it. */
    public enum Subject {
        SERVICE("SELECT EXISTS (SELECT 1 FROM service_offer WHERE id = :id AND active)", "offer_id"),
        MASTER("SELECT EXISTS (SELECT 1 FROM specialist WHERE id = :id AND active AND NOT restricted)", "specialist_id");

        private final String visible;
        private final String column;

        Subject(String visible, String column) {
            this.visible = visible;
            this.column = column;
        }

        private String from() {
            return " FROM booking_request b JOIN review r ON r.booking_id = b.id AND r.consumer_subject = b.consumer_subject AND r.published"
                    + " WHERE b." + column + " = :id AND b.status = 'completed'";
        }
    }

    private final JdbcClient jdbc;

    PublicReviewRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public boolean visible(Subject subject, UUID id) {
        return jdbc.sql(subject.visible).param("id", id).query(Boolean.class).single();
    }

    public long total(Subject subject, UUID id) {
        return jdbc.sql("SELECT count(*)" + subject.from()).param("id", id).query(Long.class).single();
    }

    /** Newest first. Only the first letter of the author's profile name leaves the database. */
    public List<PublicReview> page(Subject subject, UUID id, int size, long offset) {
        String author = "(SELECT upper(left(btrim(p.display_name), 1)) FROM user_profile p WHERE p.subject = r.consumer_subject"
                + " AND btrim(p.display_name) ~ '^[[:alpha:]]')";
        return jdbc.sql("SELECT r.rating, r.comment, r.punctual, r.quality, r.tidy, " + author + " AS author, r.created_at"
                        + subject.from() + " ORDER BY r.created_at DESC, r.id DESC LIMIT :n OFFSET :o")
                .param("id", id).param("n", size).param("o", offset)
                .query((rs, n) -> new PublicReview(rs.getInt("rating"), rs.getString("comment"), rs.getBoolean("punctual"),
                        rs.getBoolean("quality"), rs.getBoolean("tidy"), rs.getString("author"),
                        WireTime.iso(rs.getObject("created_at", OffsetDateTime.class)))).list();
    }
}
