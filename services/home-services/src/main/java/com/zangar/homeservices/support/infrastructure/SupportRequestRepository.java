package com.zangar.homeservices.support.infrastructure;

import com.zangar.homeservices.booking.application.Dtos.ThreadMessageView;
import com.zangar.homeservices.booking.application.Dtos.ThreadPhotoView;
import com.zangar.homeservices.support.application.SupportModels.SupportView;
import com.zangar.homeservices.shared.Shards;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Support requests and their threads. */
@Repository
public class SupportRequestRepository {
    private static final String COLS = "id, category, booking_id, message, status, reply, created_at, replied_at";

    private final JdbcClient jdbc;

    private final Shards shards;

    SupportRequestRepository(JdbcClient jdbc, Shards shards) {
        this.shards = shards;
        this.jdbc = jdbc;
    }

    private static SupportView map(java.sql.ResultSet rs) throws java.sql.SQLException {
        return new SupportView(rs.getObject("id", UUID.class), rs.getString("category"), rs.getObject("booking_id", UUID.class), rs.getString("message"),
                rs.getString("status"), rs.getString("reply"), rs.getObject("created_at", OffsetDateTime.class), rs.getObject("replied_at", OffsetDateTime.class));
    }

    public List<SupportView> mine(String owner) {
        return jdbc.sql("SELECT " + COLS + " FROM support_request WHERE owner_subject = :o ORDER BY created_at DESC, id LIMIT 50").param("o", owner).query((rs, n) -> map(rs)).list();
    }

    /** Serialises the creations of one user until the transaction ends. */
    public void lockOwner(String owner) {
        jdbc.sql("SELECT pg_advisory_xact_lock(hashtext(:o))").param("o", owner).query().singleRow();
    }

    public Optional<String> ownerOf(UUID id) {
        return jdbc.sql("SELECT owner_subject FROM support_request WHERE id = :id").param("id", id).query(String.class).optional();
    }

    /** Bookings with this id that are the caller's own: as customer, or as the assigned specialist. */
    public long countOwnBookings(UUID bookingId, String owner, boolean proScope) {
        String sql = proScope
                ? "SELECT count(*) FROM booking_request b JOIN specialist s ON s.id = b.specialist_id WHERE b.id = :b AND s.subject = :o AND s.active"
                : "SELECT count(*) FROM booking_request WHERE id = :b AND consumer_subject = :o";
        if (!shards.several()) {
            return jdbc.sql(sql).param("b", bookingId).param("o", owner).query(Long.class).single();
        }
        // The order lives on the shard of its city; the request about it is written on the primary.
        return shards.codes().stream().mapToLong(code -> JdbcClient.create(shards.router().sideDataSource(code))
                .sql(sql).param("b", bookingId).param("o", owner).query(Long.class).single()).sum();
    }

    public long countOpen(String owner) {
        return jdbc.sql("SELECT count(*) FROM support_request WHERE owner_subject = :o AND status = 'open'").param("o", owner).query(Long.class).single();
    }

    /** An unanswered request of this owner about the same order with the same words. */
    public Optional<UUID> openSame(String owner, UUID bookingId, String message) {
        return jdbc.sql("SELECT id FROM support_request WHERE owner_subject = :o AND booking_id = :b AND message = :m AND status = 'open' ORDER BY created_at LIMIT 1")
                .param("o", owner).param("b", bookingId).param("m", message).query(UUID.class).optional();
    }

    public void insert(UUID id, String owner, String category, UUID bookingId, String message) {
        jdbc.sql("INSERT INTO support_request(id, owner_subject, category, booking_id, message) VALUES (:id, :o, :c, :b, :m)")
                .param("id", id).param("o", owner).param("c", category).param("b", bookingId).param("m", message).update();
    }

    public void insertOpeningMessage(UUID openingId, UUID id, String role, String owner, String message) {
        jdbc.sql("INSERT INTO support_message(id, support_id, author_role, author_subject, body) VALUES (:id, :s, :r, :a, :b)")
                .param("id", openingId).param("s", id).param("r", role).param("a", owner).param("b", message).update();
    }

    public int attachOpeningPhotos(UUID openingId, UUID id, String owner, List<UUID> photoIds) {
        return jdbc.sql("UPDATE thread_photo SET support_message_id = :m WHERE support_request_id = :s AND support_message_id IS NULL AND status = 'uploaded' AND owner_subject = :o AND id IN (:ids)")
                .param("m", openingId).param("s", id).param("o", owner).param("ids", photoIds).update();
    }

    public SupportView get(UUID id) {
        return jdbc.sql("SELECT " + COLS + " FROM support_request WHERE id = :id").param("id", id).query((rs, n) -> map(rs)).single();
    }

    public Optional<SupportView> own(String owner, UUID id) {
        return jdbc.sql("SELECT " + COLS + " FROM support_request WHERE id = :id AND owner_subject = :o")
                .param("id", id).param("o", owner).query((rs, n) -> map(rs)).optional();
    }

    public int count(UUID id) {
        return jdbc.sql("SELECT count(*) FROM support_request WHERE id = :id").param("id", id).query(Integer.class).single();
    }

    public List<ThreadMessageView> thread(UUID supportId) {
        var messages = jdbc.sql("SELECT id, author_role, body, created_at FROM support_message WHERE support_id = :s ORDER BY created_at, id")
                .param("s", supportId)
                .query((rs, n) -> new ThreadMessageView(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), List.of(),
                        rs.getObject(4, OffsetDateTime.class).toString())).list();
        var links = jdbc.sql("SELECT id, owner_subject, content_type, size_bytes, storage_key, status, created_at, support_message_id FROM thread_photo WHERE support_request_id = :s AND support_message_id IS NOT NULL ORDER BY created_at, id")
                .param("s", supportId)
                .query((rs, n) -> Map.entry(rs.getObject(8, UUID.class), SupportPhotoRow.read(rs))).list();
        Map<UUID, List<SupportPhotoRow>> byMessage = new LinkedHashMap<>();
        for (var e : links) byMessage.computeIfAbsent(e.getKey(), k -> new ArrayList<>()).add(e.getValue());
        List<ThreadMessageView> out = new ArrayList<>();
        for (var m : messages) {
            List<ThreadPhotoView> views = new ArrayList<>();
            for (var p : byMessage.getOrDefault(m.id(), List.of())) views.add(new ThreadPhotoView(p.id(), p.contentType(), p.sizeBytes(), p.status(), p.createdAt()));
            out.add(new ThreadMessageView(m.id(), m.authorRole(), m.body(), views, m.createdAt()));
        }
        return out;
    }

    public Optional<ThreadMessageView> message(UUID id) {
        return jdbc.sql("SELECT id, author_role, body, created_at FROM support_message WHERE id = :id").param("id", id)
                .query((rs, n) -> new ThreadMessageView(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), List.of(),
                        rs.getObject(4, OffsetDateTime.class).toString())).optional()
                .map(m -> {
                    var photos = jdbc.sql("SELECT id, owner_subject, content_type, size_bytes, storage_key, status, created_at FROM thread_photo WHERE support_message_id = :m ORDER BY created_at, id")
                            .param("m", id).query((rs, n) -> SupportPhotoRow.read(rs)).list();
                    List<ThreadPhotoView> views = new ArrayList<>();
                    for (var p : photos) views.add(new ThreadPhotoView(p.id(), p.contentType(), p.sizeBytes(), p.status(), p.createdAt()));
                    return new ThreadMessageView(m.id(), m.authorRole(), m.body(), views, m.createdAt());
                });
    }

    /** Returns 0 when the client-generated id is already used. */
    public int insertMessage(UUID messageId, UUID supportId, String role, String author, String body) {
        return jdbc.sql("INSERT INTO support_message(id, support_id, author_role, author_subject, body) VALUES (:id, :s, :r, :a, :b) ON CONFLICT (id) DO NOTHING")
                .param("id", messageId).param("s", supportId).param("r", role).param("a", author).param("b", body).update();
    }

    public Optional<UUID> threadOfMessage(UUID messageId) {
        return jdbc.sql("SELECT support_id FROM support_message WHERE id = :id").param("id", messageId).query(UUID.class).optional();
    }

    public int attachPhotos(UUID messageId, UUID supportId, String author, boolean control, List<UUID> photoIds) {
        String ownerCheck = control ? "TRUE" : "owner_subject = :o";
        var q = jdbc.sql("UPDATE thread_photo SET support_message_id = :m WHERE support_request_id = :s AND support_message_id IS NULL AND status = 'uploaded' AND " + ownerCheck + " AND id IN (:ids)")
                .param("m", messageId).param("s", supportId).param("ids", photoIds);
        if (!control) q.param("o", author);
        return q.update();
    }

    /** The request mirrors the last Control message. */
    public void markAnswered(UUID id, String reply) {
        jdbc.sql("UPDATE support_request SET status = 'answered', reply = :b, replied_at = current_timestamp WHERE id = :id")
                .param("b", reply).param("id", id).update();
    }

    public void reopen(UUID id) {
        jdbc.sql("UPDATE support_request SET status = 'open', reply = NULL, replied_at = NULL WHERE id = :id")
                .param("id", id).update();
    }
}
