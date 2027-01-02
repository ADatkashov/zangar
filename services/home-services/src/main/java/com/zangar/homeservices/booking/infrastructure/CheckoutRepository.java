package com.zangar.homeservices.booking.infrastructure;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Consumer checkout drafts and problem photos, including their attachment during booking creation. */
@Repository
public class CheckoutRepository {
    private final JdbcClient jdbc;

    public CheckoutRepository(JdbcClient jdbc) { this.jdbc = jdbc; }

    // ---- problem photos (the customer's own, before and after the order exists) ----------------------------------

    public record ProblemPhoto(UUID id, String ownerSubject, UUID bookingId, String contentType, int sizeBytes, String storageKey, String status,
                        OffsetDateTime createdAt) {}

    private static ProblemPhoto problemPhoto(ResultSet rs, int n) throws SQLException {
        return new ProblemPhoto(rs.getObject("id", UUID.class), rs.getString("owner_subject"), rs.getObject("booking_id", UUID.class),
                rs.getString("content_type"), rs.getInt("size_bytes"), rs.getString("storage_key"), rs.getString("status"),
                rs.getObject("created_at", OffsetDateTime.class));
    }

    private static final String PHOTO_COLUMNS = "id, owner_subject, booking_id, content_type, size_bytes, storage_key, status, created_at";

    /** Serialises one customer's photo writes so the per-checkout limit cannot be exceeded by concurrent requests. */
    public void lockOwner(String owner) {
        jdbc.sql("SELECT pg_advisory_xact_lock(hashtext(:o))").param("o", "order-photo:" + owner).query().singleRow();
    }

    public long openProblemPhotos(String owner) {
        return jdbc.sql("SELECT count(*) FROM order_photo WHERE owner_subject = :o AND booking_id IS NULL").param("o", owner).query(Long.class).single();
    }

    /** Unattached photos older than the cutoff: reserved but never used. */
    public List<ProblemPhoto> staleProblemPhotos(String owner, Instant cutoff) {
        return jdbc.sql("SELECT " + PHOTO_COLUMNS + " FROM order_photo WHERE owner_subject = :o AND booking_id IS NULL AND created_at < :c")
                .param("o", owner).param("c", cutoff.atOffset(java.time.ZoneOffset.UTC)).query(CheckoutRepository::problemPhoto).list();
    }

    public void insertProblemPhoto(UUID id, String owner, String contentType, int size, String key) {
        jdbc.sql("INSERT INTO order_photo(id, owner_subject, content_type, size_bytes, storage_key) VALUES (:id, :o, :ct, :sz, :k)")
                .param("id", id).param("o", owner).param("ct", contentType).param("sz", size).param("k", key).update();
    }

    public Optional<ProblemPhoto> problemPhoto(UUID id) {
        return jdbc.sql("SELECT " + PHOTO_COLUMNS + " FROM order_photo WHERE id = :id").param("id", id).query(CheckoutRepository::problemPhoto).optional();
    }

    /** The owner's photo, whether still unattached or attached to one of their orders. Another user's id reads as missing. */
    public Optional<ProblemPhoto> ownProblemPhoto(String owner, UUID id) {
        return jdbc.sql("SELECT " + PHOTO_COLUMNS + " FROM order_photo WHERE id = :id AND owner_subject = :o").param("id", id).param("o", owner)
                .query(CheckoutRepository::problemPhoto).optional();
    }

    public boolean markProblemPhotoUploaded(UUID id, String key) {
        return jdbc.sql("UPDATE order_photo SET storage_key = :key, status = 'uploaded', uploaded_at = current_timestamp WHERE id = :id AND status = 'requested'")
                .param("id", id).param("key", key).update() > 0;
    }

    /** Only an unattached photo can be removed; one that belongs to an order stays with the order. */
    public boolean deleteOpenProblemPhoto(String owner, UUID id) {
        return jdbc.sql("DELETE FROM order_photo WHERE id = :id AND owner_subject = :o AND booking_id IS NULL").param("id", id).param("o", owner).update() > 0;
    }

    /** Attaches exactly these uploaded, unattached photos of the owner to the order; false if any of them does not qualify. */
    public boolean attachProblemPhotos(String owner, UUID bookingId, List<UUID> ids) {
        if (ids.isEmpty()) return true;
        int n = jdbc.sql("UPDATE order_photo SET booking_id = :b WHERE owner_subject = :o AND booking_id IS NULL AND status = 'uploaded' AND id IN (:ids)")
                .param("b", bookingId).param("o", owner).param("ids", ids).update();
        return n == ids.size();
    }

    public List<ProblemPhoto> problemPhotosOf(UUID bookingId) {
        return jdbc.sql("SELECT " + PHOTO_COLUMNS + " FROM order_photo WHERE booking_id = :b AND status = 'uploaded' ORDER BY created_at, id")
                .param("b", bookingId).query(CheckoutRepository::problemPhoto).list();
    }

    // ---- unfinished checkout ---------------------------------------------------------------------------------------

    public Optional<String> draft(String owner, UUID offerId) {
        return jdbc.sql("SELECT payload::text FROM order_draft WHERE owner_subject = :o AND offer_id = :f").param("o", owner).param("f", offerId)
                .query(String.class).optional();
    }

    public void putDraft(String owner, UUID offerId, String json) {
        jdbc.sql("""
                INSERT INTO order_draft(owner_subject, offer_id, payload) VALUES (:o, :f, CAST(:p AS jsonb))
                ON CONFLICT (owner_subject, offer_id) DO UPDATE SET payload = EXCLUDED.payload, updated_at = current_timestamp""")
                .param("o", owner).param("f", offerId).param("p", json).update();
    }

    public void deleteDraft(String owner, UUID offerId) {
        jdbc.sql("DELETE FROM order_draft WHERE owner_subject = :o AND offer_id = :f").param("o", owner).param("f", offerId).update();
    }

    public void deleteOldDrafts(String owner, Instant cutoff) {
        jdbc.sql("DELETE FROM order_draft WHERE owner_subject = :o AND updated_at < :c AND city_open(city_id)").param("o", owner).param("c", cutoff.atOffset(java.time.ZoneOffset.UTC)).update();
    }
}
