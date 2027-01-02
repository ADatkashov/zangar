package com.zangar.homeservices.disputes.infrastructure;

import com.zangar.homeservices.booking.application.Dtos.ThreadMessageView;
import com.zangar.homeservices.booking.application.Dtos.ThreadPhotoView;
import com.zangar.homeservices.disputes.application.DisputeViews.*;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import static com.zangar.homeservices.shared.WireTime.iso;

@Repository
public class DisputeRepository {
    private final JdbcClient jdbc;

    public DisputeRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public boolean hasOpenDispute(UUID booking) {
        return jdbc.sql("SELECT count(*) FROM dispute WHERE booking_id = :b AND status = 'open'").param("b", booking).query(Integer.class).single() > 0;
    }

    /** Disputes on the specialist's jobs (newest first). No consumer identity is exposed. */
    public List<ProDisputeView> proDisputesOf(UUID specialistId) {
        return jdbc.sql("""
                SELECT d.id, d.booking_id, b.order_number, o.title, b.slot_start, d.reason, d.description, d.status, d.resolution, d.created_at, d.resolved_at
                FROM dispute d
                JOIN booking_request b ON b.id = d.booking_id
                JOIN service_offer o ON o.id = b.offer_id
                WHERE b.specialist_id = :s ORDER BY d.created_at DESC, d.id LIMIT 200""")
                .param("s", specialistId)
                .query((rs, n) -> new ProDisputeView(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4),
                        iso(rs.getObject(5, OffsetDateTime.class)), rs.getString(6), rs.getString(7), rs.getString(8), rs.getString(9),
                        iso(rs.getObject(10, OffsetDateTime.class)),
                        rs.getObject(11, OffsetDateTime.class) == null ? null : iso(rs.getObject(11, OffsetDateTime.class)))).list();
    }

    /** One dispute, only when its booking belongs to the specialist (otherwise indistinguishable from missing). */
    public Optional<DisputeView> disputeForSpecialist(UUID specialistId, UUID disputeId) {
        return jdbc.sql("""
                SELECT d.id, d.booking_id, d.reason, d.description, d.status, d.resolution, d.created_at, d.resolved_at, d.opened_by
                FROM dispute d JOIN booking_request b ON b.id = d.booking_id
                WHERE d.id = :id AND b.specialist_id = :s""")
                .param("id", disputeId).param("s", specialistId)
                .query((rs, n) -> new DisputeView(rs.getObject("id", UUID.class), rs.getObject("booking_id", UUID.class), rs.getString("reason"),
                        rs.getString("description"), rs.getString("status"), rs.getString("resolution"),
                        iso(rs.getObject("created_at", OffsetDateTime.class)),
                        rs.getObject("resolved_at", OffsetDateTime.class) == null ? null : iso(rs.getObject("resolved_at", OffsetDateTime.class)),
                        rs.getString("opened_by"))).optional();
    }

    /** Throws DuplicateKeyException when the booking already has an open dispute. */
    public void insertDispute(UUID id, UUID booking, String consumer, String reason, String description) {
        jdbc.sql("INSERT INTO dispute(id, booking_id, consumer_subject, reason, description) VALUES (:id, :b, :c, :r, :d)")
                .param("id", id).param("b", booking).param("c", consumer).param("r", reason).param("d", description).update();
    }

    private static final String DISPUTE_SELECT =
            "SELECT id, booking_id, reason, description, status, resolution, created_at, resolved_at, opened_by FROM dispute ";

    private static DisputeView disputeRow(java.sql.ResultSet rs, int n) throws java.sql.SQLException {
        return new DisputeView(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4), rs.getString(5),
                rs.getString(6), iso(rs.getObject(7, OffsetDateTime.class)), rs.getObject(8, OffsetDateTime.class) == null ? null : iso(rs.getObject(8, OffsetDateTime.class)),
                rs.getString(9));
    }

    /** The company's dispute belongs to the customer's order, so the customer reads and answers it like their own. */
    public void insertCompanyDispute(UUID id, UUID booking, String reason, String description) {
        jdbc.sql("""
                INSERT INTO dispute(id, booking_id, consumer_subject, reason, description, opened_by)
                SELECT :id, b.id, b.consumer_subject, :r, :d, 'business' FROM booking_request b WHERE b.id = :b""")
                .param("id", id).param("b", booking).param("r", reason).param("d", description).update();
    }

    public List<DisputeView> disputes(UUID booking) {
        return jdbc.sql(DISPUTE_SELECT + "WHERE booking_id = :b ORDER BY created_at, id").param("b", booking).query(DisputeRepository::disputeRow).list();
    }

    List<DisputeView> openDisputes() {
        return jdbc.sql(DISPUTE_SELECT + "WHERE status = 'open' ORDER BY created_at, id LIMIT 200").query(DisputeRepository::disputeRow).list();
    }

    /** Control's dispute queue: every status, newest first, with order context (no consumer identity). */
    public List<ControlDisputeView> controlDisputes() {
        return jdbc.sql("""
                SELECT d.id, d.booking_id, d.reason, d.description, d.status, d.resolution, d.created_at, d.resolved_at,
                       b.order_number, o.title, p.name, sp.name, b.price_type, b.price_from, b.currency, b.slot_start,
                       (SELECT ev.created_at FROM booking_event ev WHERE ev.booking_id = b.id AND ev.to_status = 'completed' ORDER BY ev.id DESC LIMIT 1)
                FROM dispute d
                JOIN booking_request b ON b.id = d.booking_id
                JOIN service_offer o ON o.id = b.offer_id
                JOIN partner p ON p.id = b.partner_id
                LEFT JOIN specialist sp ON sp.id = b.specialist_id
                ORDER BY d.created_at DESC, d.id DESC LIMIT 200""")
                .query((rs, n) -> new ControlDisputeView(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class),
                        rs.getString(3), rs.getString(4), rs.getString(5), rs.getString(6),
                        iso(rs.getObject(7, OffsetDateTime.class)),
                        rs.getObject(8, OffsetDateTime.class) == null ? null : iso(rs.getObject(8, OffsetDateTime.class)),
                        rs.getString(9), rs.getString(10), rs.getString(11), rs.getString(12),
                        rs.getString(13), rs.getObject(14, Integer.class), rs.getString(15),
                        iso(rs.getObject(16, OffsetDateTime.class)),
                        rs.getObject(17, OffsetDateTime.class) == null ? null : iso(rs.getObject(17, OffsetDateTime.class)))).list();
    }

    public Optional<DisputeView> dispute(UUID id) {
        return jdbc.sql(DISPUTE_SELECT + "WHERE id = :id").param("id", id).query(DisputeRepository::disputeRow).optional();
    }

    /** Guarded UPDATE: only an open dispute can be decided, exactly once. */
    public boolean resolveDispute(UUID id, String outcome, String resolution, String by) {
        return jdbc.sql("UPDATE dispute SET status = :o, resolution = :r, resolved_by = :by, resolved_at = current_timestamp WHERE id = :id AND status = 'open'")
                .param("o", outcome).param("r", resolution).param("by", by).param("id", id).update() == 1;
    }

    /** Guarded UPDATE: only the opening consumer can withdraw an open dispute, exactly once. */
    public boolean cancelDispute(UUID id, String consumer) {
        return jdbc.sql("UPDATE dispute SET status = 'cancelled', resolved_at = current_timestamp WHERE id = :id AND consumer_subject = :c AND opened_by = 'consumer' AND status = 'open'")
                .param("id", id).param("c", consumer).update() == 1;
    }

    // ---- dispute threads (messages and their photos) ------------------------------------------------------------------

    /** A thread photo row (all the service needs to confirm, serve or clean it up). */
    public record ThreadPhoto(UUID id, String owner, String contentType, int sizeBytes, String storageKey, String status, String createdAt) {}

    private static ThreadPhoto threadPhotoRow(java.sql.ResultSet rs, int n) throws java.sql.SQLException {
        return new ThreadPhoto(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getInt(4), rs.getString(5), rs.getString(6),
                iso(rs.getObject(7, OffsetDateTime.class)));
    }

    private static final String THREAD_PHOTO_SELECT =
            "SELECT id, owner_subject, content_type, size_bytes, storage_key, status, created_at FROM thread_photo ";

    public static ThreadPhotoView threadPhotoView(ThreadPhoto p) {
        return new ThreadPhotoView(p.id(), p.contentType(), p.sizeBytes(), p.status(), p.createdAt());
    }

    /** One message with its attached photos, or empty. Photos load in their own query and are grouped by message. */
    public Optional<ThreadMessageView> disputeMessage(UUID id) {
        return jdbc.sql("SELECT id, author_role, body, created_at FROM dispute_message WHERE id = :id").param("id", id)
                .query((rs, n) -> new ThreadMessageView(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), List.of(),
                        iso(rs.getObject(4, OffsetDateTime.class)))).optional()
                .map(m -> withDisputePhotos(m, photosOfDisputeMessage(id)));
    }

    public List<ThreadMessageView> disputeMessages(UUID disputeId) {
        var messages = jdbc.sql("SELECT id, author_role, body, created_at FROM dispute_message WHERE dispute_id = :d ORDER BY created_at, id")
                .param("d", disputeId)
                .query((rs, n) -> new ThreadMessageView(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), List.of(),
                        iso(rs.getObject(4, OffsetDateTime.class)))).list();
        var links = jdbc.sql(THREAD_PHOTO_SELECT.replace("FROM thread_photo", ", dispute_message_id FROM thread_photo") + "WHERE dispute_id = :d AND dispute_message_id IS NOT NULL ORDER BY created_at, id")
                .param("d", disputeId)
                .query((rs, n) -> new java.util.AbstractMap.SimpleEntry<>(rs.getObject(8, UUID.class), threadPhotoRow(rs, n))).list();
        java.util.Map<UUID, List<ThreadPhoto>> byMessage = new java.util.LinkedHashMap<>();
        for (var e : links) byMessage.computeIfAbsent(e.getKey(), k -> new java.util.ArrayList<>()).add(e.getValue());
        List<ThreadMessageView> out = new java.util.ArrayList<>();
        for (var m : messages) out.add(withDisputePhotos(m, byMessage.getOrDefault(m.id(), List.of())));
        return out;
    }

    private ThreadMessageView withDisputePhotos(ThreadMessageView m, List<ThreadPhoto> photos) {
        List<ThreadPhotoView> views = new java.util.ArrayList<>();
        for (var p : photos) views.add(threadPhotoView(p));
        return new ThreadMessageView(m.id(), m.authorRole(), m.body(), views, m.createdAt());
    }

    private List<ThreadPhoto> photosOfDisputeMessage(UUID messageId) {
        return jdbc.sql(THREAD_PHOTO_SELECT + "WHERE dispute_message_id = :m ORDER BY created_at, id")
                .param("m", messageId).query(DisputeRepository::threadPhotoRow).list();
    }

    /** Inserts the message; false when the client-generated id already exists (a retry). */
    public boolean insertDisputeMessage(UUID id, UUID disputeId, String role, String author, String body) {
        return jdbc.sql("INSERT INTO dispute_message(id, dispute_id, author_role, author_subject, body) VALUES (:id, :d, :r, :a, :b) ON CONFLICT (id) DO NOTHING")
                .param("id", id).param("d", disputeId).param("r", role).param("a", author).param("b", body).update() == 1;
    }

    /** Attaches exactly the listed photos (this dispute, uploaded, not yet attached; the owner's own for a consumer). */
    public boolean attachDisputePhotos(UUID disputeId, UUID messageId, String ownerOrNull, List<UUID> ids) {
        if (ids.isEmpty()) return true;
        String ownerCheck = ownerOrNull == null ? "TRUE" : "owner_subject = :o";
        var q = jdbc.sql("UPDATE thread_photo SET dispute_message_id = :m WHERE dispute_id = :d AND dispute_message_id IS NULL AND status = 'uploaded' AND " + ownerCheck + " AND id IN (:ids)"
                + " AND EXISTS (SELECT 1 FROM dispute_message WHERE id = :m AND dispute_id = :d)")
                .param("m", messageId).param("d", disputeId).param("ids", ids);
        if (ownerOrNull != null) q.param("o", ownerOrNull);
        return q.update() == ids.size();
    }

    public int openDisputePhotos(String owner, UUID disputeId) {
        return jdbc.sql("SELECT count(*) FROM thread_photo WHERE owner_subject = :o AND dispute_id = :d AND dispute_message_id IS NULL")
                .param("o", owner).param("d", disputeId).query(Integer.class).single();
    }

    public List<ThreadPhoto> staleDisputePhotos(String owner, UUID disputeId, java.time.Instant before) {
        return jdbc.sql(THREAD_PHOTO_SELECT + "WHERE owner_subject = :o AND dispute_id = :d AND dispute_message_id IS NULL AND status = 'requested' AND created_at < :before")
                .param("o", owner).param("d", disputeId).param("before", java.sql.Timestamp.from(before)).query(DisputeRepository::threadPhotoRow).list();
    }

    public boolean deleteOpenDisputePhoto(String owner, UUID disputeId, UUID id) {
        return jdbc.sql("DELETE FROM thread_photo WHERE id = :id AND owner_subject = :o AND dispute_id = :d AND dispute_message_id IS NULL")
                .param("id", id).param("o", owner).param("d", disputeId).update() == 1;
    }

    public void insertDisputePhoto(UUID id, String owner, UUID disputeId, String contentType, int sizeBytes, String key) {
        jdbc.sql("INSERT INTO thread_photo(id, owner_subject, dispute_id, content_type, size_bytes, storage_key) VALUES (:id, :o, :d, :c, :s, :k)")
                .param("id", id).param("o", owner).param("d", disputeId).param("c", contentType).param("s", sizeBytes).param("k", key).update();
    }

    public Optional<ThreadPhoto> disputePhoto(UUID id) {
        return jdbc.sql(THREAD_PHOTO_SELECT + "WHERE id = :id").param("id", id).query(DisputeRepository::threadPhotoRow).optional();
    }

    public boolean markDisputePhotoUploaded(UUID id, String key) {
        return jdbc.sql("UPDATE thread_photo SET storage_key = :key, status = 'uploaded', uploaded_at = current_timestamp WHERE id = :id AND status = 'requested'")
                .param("id", id).param("key", key).update() == 1;
    }

    public Optional<String> uploadedDisputePhotoKey(UUID disputeId, UUID photoId) {
        return jdbc.sql("SELECT storage_key FROM thread_photo WHERE id = :id AND dispute_id = :d AND status = 'uploaded'")
                .param("id", photoId).param("d", disputeId).query(String.class).optional();
    }

    public Optional<UUID> disputeMessageDispute(UUID messageId) {
        return jdbc.sql("SELECT dispute_id FROM dispute_message WHERE id = :id").param("id", messageId).query(UUID.class).optional();
    }

    public Optional<UUID> disputePhotoDispute(UUID photoId) {
        return jdbc.sql("SELECT dispute_id FROM thread_photo WHERE id = :id").param("id", photoId).query(UUID.class).optional();
    }

    /** All disputes of the partner's bookings (newest first); {@code status} narrows the list when given. */
    public List<PartnerDisputeView> partnerDisputesAll(UUID partnerId, UUID specialistId, String status) {
        return jdbc.sql("""
                        SELECT d.id, d.booking_id, b.order_number, o.title, b.slot_start, d.reason, d.description, d.status, d.resolution, d.created_at, d.resolved_at
                        FROM dispute d
                        JOIN booking_request b ON b.id = d.booking_id
                        JOIN service_offer o ON o.id = b.offer_id
                        WHERE b.partner_id = :p AND (CAST(:s AS text) IS NULL OR d.status = :s)
                          AND (CAST(:sp AS uuid) IS NULL OR b.specialist_id = :sp)
                        ORDER BY d.created_at DESC, d.id LIMIT 200""")
                .param("p", partnerId).param("s", status).param("sp", specialistId)
                .query((rs, n) -> new PartnerDisputeView(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4),
                        iso(rs.getObject(5, OffsetDateTime.class)), rs.getString(6), rs.getString(7), rs.getString(8), rs.getString(9),
                        iso(rs.getObject(10, OffsetDateTime.class)),
                        rs.getObject(11, OffsetDateTime.class) == null ? null : iso(rs.getObject(11, OffsetDateTime.class)))).list();
    }
}
