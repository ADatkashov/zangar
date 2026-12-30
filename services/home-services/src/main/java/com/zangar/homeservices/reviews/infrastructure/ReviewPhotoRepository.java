package com.zangar.homeservices.reviews.infrastructure;

import com.zangar.homeservices.reviews.application.ReviewDtos.ReviewPhotoView;
import com.zangar.homeservices.shared.WireTime;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The customer's review photos, separate from the master's evidence and the problem photos. */
@Repository
public class ReviewPhotoRepository {
    private final JdbcClient jdbc;

    ReviewPhotoRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public record ReviewPhoto(UUID id, String owner, UUID reviewId, String contentType, int sizeBytes, String storageKey, String status, OffsetDateTime createdAt) {}

    private static ReviewPhoto photoRow(ResultSet rs, int n) throws SQLException {
        return new ReviewPhoto(rs.getObject("id", UUID.class), rs.getString("owner_subject"), rs.getObject("review_id", UUID.class),
                rs.getString("content_type"), rs.getInt("size_bytes"), rs.getString("storage_key"), rs.getString("status"),
                rs.getObject("created_at", OffsetDateTime.class));
    }

    private static final String PHOTO_SELECT = "SELECT id, owner_subject, review_id, content_type, size_bytes, storage_key, status, created_at FROM review_photo ";

    /** Serialises one customer's photo reservations so the open-photo limit cannot be exceeded by concurrent requests. */
    public void lockOwner(String owner) {
        jdbc.sql("SELECT pg_advisory_xact_lock(hashtextextended(:k, 0))").param("k", "review-photo:" + owner).query(Object.class).optional();
    }

    public int openPhotos(String owner) {
        return jdbc.sql("SELECT count(*) FROM review_photo WHERE owner_subject = :o AND review_id IS NULL").param("o", owner).query(Integer.class).single();
    }

    public List<ReviewPhoto> stalePhotos(String owner, Instant cutoff) {
        return jdbc.sql(PHOTO_SELECT + "WHERE owner_subject = :o AND review_id IS NULL AND created_at < :c")
                .param("o", owner).param("c", cutoff.atOffset(java.time.ZoneOffset.UTC)).query(ReviewPhotoRepository::photoRow).list();
    }

    public void insertPhoto(UUID id, String owner, String contentType, int size, String key) {
        jdbc.sql("INSERT INTO review_photo(id, owner_subject, content_type, size_bytes, storage_key) VALUES (:id, :o, :c, :s, :k)")
                .param("id", id).param("o", owner).param("c", contentType).param("s", size).param("k", key).update();
    }

    public Optional<ReviewPhoto> photo(UUID id) { return jdbc.sql(PHOTO_SELECT + "WHERE id = :id").param("id", id).query(ReviewPhotoRepository::photoRow).optional(); }

    public Optional<ReviewPhoto> ownPhoto(String owner, UUID id) {
        return jdbc.sql(PHOTO_SELECT + "WHERE id = :id AND owner_subject = :o").param("id", id).param("o", owner).query(ReviewPhotoRepository::photoRow).optional();
    }

    public boolean markPhotoUploaded(UUID id, String key) {
        return jdbc.sql("UPDATE review_photo SET storage_key = :key, status = 'uploaded', uploaded_at = current_timestamp WHERE id = :id AND status = 'requested'").param("id", id).param("key", key).update() == 1;
    }

    public boolean deleteOpenPhoto(String owner, UUID id) {
        return jdbc.sql("DELETE FROM review_photo WHERE id = :id AND owner_subject = :o AND review_id IS NULL").param("id", id).param("o", owner).update() == 1;
    }

    /** Attaches exactly the listed photos (own, uploaded, not yet used) to the review; false when any of them does not qualify. */
    public boolean attachPhotos(String owner, UUID review, List<UUID> ids) {
        if (ids.isEmpty()) return true;
        int n = jdbc.sql("UPDATE review_photo SET review_id = :r WHERE owner_subject = :o AND review_id IS NULL AND status = 'uploaded' AND id IN (:ids)")
                .param("r", review).param("o", owner).param("ids", ids).update();
        return n == ids.size();
    }

    public List<ReviewPhoto> photosOfReview(UUID review) {
        return jdbc.sql(PHOTO_SELECT + "WHERE review_id = :r AND status = 'uploaded' ORDER BY created_at, id").param("r", review).query(ReviewPhotoRepository::photoRow).list();
    }

    public Optional<ReviewPhoto> photoOfReview(UUID review, UUID id) {
        return jdbc.sql(PHOTO_SELECT + "WHERE id = :id AND review_id = :r AND status = 'uploaded'").param("id", id).param("r", review).query(ReviewPhotoRepository::photoRow).optional();
    }

    public static List<ReviewPhotoView> photoViews(List<ReviewPhoto> photos) {
        List<ReviewPhotoView> out = new ArrayList<>();
        for (ReviewPhoto p : photos) out.add(view(p));
        return out;
    }

    public static ReviewPhotoView view(ReviewPhoto p) {
        return new ReviewPhotoView(p.id(), p.contentType(), p.sizeBytes(), p.status(), WireTime.isoOrNull(p.createdAt()));
    }
}
