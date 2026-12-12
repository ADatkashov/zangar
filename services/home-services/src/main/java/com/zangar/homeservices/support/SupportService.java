package com.zangar.homeservices.support;

import com.zangar.homeservices.booking.Dtos.RequestThreadPhoto;
import com.zangar.homeservices.booking.Dtos.ThreadMessageInput;
import com.zangar.homeservices.booking.Dtos.ThreadMessageView;
import com.zangar.homeservices.booking.Dtos.ThreadPhotoUpload;
import com.zangar.homeservices.booking.Dtos.ThreadPhotoView;
import com.zangar.homeservices.booking.PhotoStorage;
import com.zangar.homeservices.booking.Dtos.PhotoViewUrl;
import com.zangar.homeservices.support.SupportController.SupportInput;
import com.zangar.homeservices.support.SupportController.SupportView;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

@Service
class SupportService {
    private static final Logger log = LoggerFactory.getLogger(SupportService.class);
    static final int MAX_OPEN_PER_USER = 5;
    static final int MAX_THREAD_PHOTOS = 5;
    private static final Duration THREAD_PHOTO_TTL = Duration.ofHours(24);
    private static final String COLS = "id, category, booking_id, message, status, reply, created_at, replied_at";

    record Result(SupportView view, boolean created) {}
    record Posted(ThreadMessageView view, boolean created) {}
    private record PhotoRow(UUID id, String owner, String contentType, int sizeBytes, String storageKey, String status, String createdAt) {}

    private final JdbcClient jdbc;
    private final PhotoStorage storage;
    private final Clock clock;

    SupportService(JdbcClient jdbc, PhotoStorage storage, Clock clock) {
        this.jdbc = jdbc;
        this.storage = storage;
        this.clock = clock;
    }

    private static SupportView map(java.sql.ResultSet rs) throws java.sql.SQLException {
        return new SupportView(rs.getObject("id", UUID.class), rs.getString("category"), rs.getObject("booking_id", UUID.class), rs.getString("message"),
                rs.getString("status"), rs.getString("reply"), rs.getObject("created_at", OffsetDateTime.class), rs.getObject("replied_at", OffsetDateTime.class));
    }

    List<SupportView> mine(String owner) {
        return jdbc.sql("SELECT " + COLS + " FROM support_request WHERE owner_subject = :o ORDER BY created_at DESC, id LIMIT 50").param("o", owner).query((rs, n) -> map(rs)).list();
    }

    @Transactional
    Result create(String owner, UUID id, SupportInput in) {
        jdbc.sql("SELECT pg_advisory_xact_lock(hashtext(:o))").param("o", owner).query().singleRow();
        var existing = jdbc.sql("SELECT owner_subject FROM support_request WHERE id = :id").param("id", id).query(String.class).optional();
        if (existing.isPresent()) {
            if (!existing.get().equals(owner)) throw notFound();
            return new Result(get(id), false);
        }
        String message = in.message().strip();
        if (message.length() < 5) throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_support_request", "Message is too short");
        if (in.bookingId() != null) {
            // Only the customer's own order may be attached; someone else's id is indistinguishable from a missing one.
            boolean own = jdbc.sql("SELECT count(*) FROM booking_request WHERE id = :b AND consumer_subject = :o").param("b", in.bookingId()).param("o", owner).query(Long.class).single() > 0;
            if (!own) throw new ApiException(HttpStatus.NOT_FOUND, "booking_not_found", "Order not found");
        }
        long open = jdbc.sql("SELECT count(*) FROM support_request WHERE owner_subject = :o AND status = 'open'").param("o", owner).query(Long.class).single();
        if (open >= MAX_OPEN_PER_USER) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "support_limit", "At most " + MAX_OPEN_PER_USER + " open requests");
        jdbc.sql("INSERT INTO support_request(id, owner_subject, category, booking_id, message) VALUES (:id, :o, :c, :b, :m)")
                .param("id", id).param("o", owner).param("c", in.category()).param("b", in.bookingId()).param("m", message).update();
        return new Result(get(id), true);
    }

    List<SupportView> queue(String status) {
        return jdbc.sql("SELECT " + COLS + " FROM support_request WHERE status = :s ORDER BY created_at, id LIMIT 100").param("s", status).query((rs, n) -> map(rs)).list();
    }

    @Transactional
    SupportView reply(UUID id, String text) {
        String reply = text.strip();
        if (reply.isEmpty()) throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_reply", "Reply is required");
        int n = jdbc.sql("UPDATE support_request SET status = 'answered', reply = :r, replied_at = current_timestamp WHERE id = :id AND status = 'open'").param("id", id).param("r", reply).update();
        if (n == 0) {
            if (jdbc.sql("SELECT count(*) FROM support_request WHERE id = :id").param("id", id).query(Long.class).single() == 0) throw notFound();
            throw new ApiException(HttpStatus.CONFLICT, "already_answered", "Request is already answered");
        }
        jdbc.sql("INSERT INTO support_message(id, support_id, author_role, author_subject, body) VALUES (:id, :s, 'control', 'control', :b)")
                .param("id", UUID.randomUUID()).param("s", id).param("b", reply).update();
        return get(id);
    }

    private SupportView get(UUID id) {
        return jdbc.sql("SELECT " + COLS + " FROM support_request WHERE id = :id").param("id", id).query((rs, n) -> map(rs)).single();
    }

    private SupportView own(String owner, UUID id) {
        return jdbc.sql("SELECT " + COLS + " FROM support_request WHERE id = :id AND owner_subject = :o")
                .param("id", id).param("o", owner).query((rs, n) -> map(rs)).optional().orElseThrow(SupportService::notFound);
    }

    private static ApiException notFound() { return new ApiException(HttpStatus.NOT_FOUND, "support_request_not_found", "Request not found"); }

    // ---- support threads ----------------------------------------------------------------------------------------------

    List<ThreadMessageView> messages(String owner, UUID id) {
        own(owner, id);
        return thread(id);
    }

    List<ThreadMessageView> controlMessages(UUID id) {
        requireExists(id);
        return thread(id);
    }

    private void requireExists(UUID id) {
        Integer n = jdbc.sql("SELECT count(*) FROM support_request WHERE id = :id").param("id", id).query(Integer.class).single();
        if (n == 0) throw notFound();
    }

    private List<ThreadMessageView> thread(UUID supportId) {
        var messages = jdbc.sql("SELECT id, author_role, body, created_at FROM support_message WHERE support_id = :s ORDER BY created_at, id")
                .param("s", supportId)
                .query((rs, n) -> new ThreadMessageView(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), List.of(),
                        rs.getObject(4, OffsetDateTime.class).toString())).list();
        var links = jdbc.sql("SELECT id, owner_subject, content_type, size_bytes, storage_key, status, created_at, support_message_id FROM thread_photo WHERE support_request_id = :s AND support_message_id IS NOT NULL ORDER BY created_at, id")
                .param("s", supportId)
                .query((rs, n) -> Map.entry(rs.getObject(8, UUID.class), photoRow(rs))).list();
        Map<UUID, List<PhotoRow>> byMessage = new LinkedHashMap<>();
        for (var e : links) byMessage.computeIfAbsent(e.getKey(), k -> new ArrayList<>()).add(e.getValue());
        List<ThreadMessageView> out = new ArrayList<>();
        for (var m : messages) {
            List<ThreadPhotoView> views = new ArrayList<>();
            for (var p : byMessage.getOrDefault(m.id(), List.of())) views.add(new ThreadPhotoView(p.id(), p.contentType(), p.sizeBytes(), p.status(), p.createdAt()));
            out.add(new ThreadMessageView(m.id(), m.authorRole(), m.body(), views, m.createdAt()));
        }
        return out;
    }

    private Optional<ThreadMessageView> message(UUID id) {
        return jdbc.sql("SELECT id, author_role, body, created_at FROM support_message WHERE id = :id").param("id", id)
                .query((rs, n) -> new ThreadMessageView(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), List.of(),
                        rs.getObject(4, OffsetDateTime.class).toString())).optional()
                .map(m -> {
                    var photos = jdbc.sql("SELECT id, owner_subject, content_type, size_bytes, storage_key, status, created_at FROM thread_photo WHERE support_message_id = :m ORDER BY created_at, id")
                            .param("m", id).query((rs, n) -> photoRow(rs)).list();
                    List<ThreadPhotoView> views = new ArrayList<>();
                    for (var p : photos) views.add(new ThreadPhotoView(p.id(), p.contentType(), p.sizeBytes(), p.status(), p.createdAt()));
                    return new ThreadMessageView(m.id(), m.authorRole(), m.body(), views, m.createdAt());
                });
    }

    private static PhotoRow photoRow(java.sql.ResultSet rs) throws java.sql.SQLException {
        return new PhotoRow(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getInt(4), rs.getString(5), rs.getString(6),
                rs.getObject(7, OffsetDateTime.class).toString());
    }

    /**
     * Posts one thread message (client-generated id: a retry replays). A consumer reply reopens the request and
     * clears the mirrored last reply; a Control reply answers it again. The thread itself is the source of truth.
     */
    @Transactional
    Posted postMessage(String author, String role, UUID supportId, ThreadMessageInput in) {
        if ("control".equals(role)) requireExists(supportId); else own(author, supportId);
        String body = in.body().strip();
        List<UUID> photoIds = in.photoIds() == null ? List.of() : in.photoIds().stream().distinct().toList();
        if (in.photoIds() != null && photoIds.size() != in.photoIds().size()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_photos", "A photo is listed twice");
        }
        int inserted = jdbc.sql("INSERT INTO support_message(id, support_id, author_role, author_subject, body) VALUES (:id, :s, :r, :a, :b) ON CONFLICT (id) DO NOTHING")
                .param("id", in.id()).param("s", supportId).param("r", role).param("a", author).param("b", body).update();
        if (inserted == 0) {
            var existing = jdbc.sql("SELECT support_id FROM support_message WHERE id = :id").param("id", in.id()).query(UUID.class).optional();
            if (existing.isEmpty() || !existing.get().equals(supportId)) {
                throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "This message id belongs to another thread");
            }
            return new Posted(message(in.id()).orElseThrow(), false);
        }
        if (!photoIds.isEmpty()) {
            String ownerCheck = "control".equals(role) ? "TRUE" : "owner_subject = :o";
            var q = jdbc.sql("UPDATE thread_photo SET support_message_id = :m WHERE support_request_id = :s AND support_message_id IS NULL AND status = 'uploaded' AND " + ownerCheck + " AND id IN (:ids)")
                    .param("m", in.id()).param("s", supportId).param("ids", photoIds);
            if (!"control".equals(role)) q.param("o", author);
            if (q.update() != photoIds.size()) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_photos", "A photo is missing, not uploaded or already used");
            }
        }
        if ("control".equals(role)) {
            jdbc.sql("UPDATE support_request SET status = 'answered', reply = :b, replied_at = current_timestamp WHERE id = :id")
                    .param("b", body).param("id", supportId).update();
        } else {
            jdbc.sql("UPDATE support_request SET status = 'open', reply = NULL, replied_at = NULL WHERE id = :id")
                    .param("id", supportId).update();
        }
        return new Posted(message(in.id()).orElseThrow(), true);
    }

    // ---- support thread photos ------------------------------------------------------------------------------------------

    private ApiException photoNotFound() { return new ApiException(HttpStatus.NOT_FOUND, "photo_not_found", "Photo not found"); }

    private void removeObject(String key, UUID id) {
        Runnable remove = () -> {
            try {
                storage.deleteImage(key);
            } catch (RuntimeException e) {
                log.warn("could not remove abandoned support thread photo object {}", id);
            }
        };
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override public void afterCommit() { remove.run(); }
            });
        } else {
            remove.run();
        }
    }

    /** Reserves a thread photo against the caller's own support request; nothing stored without a provider (503). */
    @Transactional
    ThreadPhotoUpload requestPhoto(String owner, UUID supportId, RequestThreadPhoto req) {
        own(owner, supportId);
        var stale = jdbc.sql("SELECT id, owner_subject, content_type, size_bytes, storage_key, status, created_at FROM thread_photo WHERE owner_subject = :o AND support_request_id = :s AND support_message_id IS NULL AND status = 'requested' AND created_at < :before")
                .param("o", owner).param("s", supportId).param("before", java.sql.Timestamp.from(clock.instant().minus(THREAD_PHOTO_TTL)))
                .query((rs, n) -> photoRow(rs)).list();
        for (var p : stale) {
            int deleted = jdbc.sql("DELETE FROM thread_photo WHERE id = :id AND owner_subject = :o AND support_message_id IS NULL")
                    .param("id", p.id()).param("o", owner).update();
            if (deleted == 1) removeObject(p.storageKey(), p.id());
        }
        long open = jdbc.sql("SELECT count(*) FROM thread_photo WHERE owner_subject = :o AND support_request_id = :s AND support_message_id IS NULL")
                .param("o", owner).param("s", supportId).query(Long.class).single();
        if (open >= MAX_THREAD_PHOTOS) {
            throw new ApiException(HttpStatus.CONFLICT, "photo_limit", "At most " + MAX_THREAD_PHOTOS + " unattached photos per request");
        }
        UUID id = UUID.randomUUID();
        String key = "support-photos/" + supportId + "/" + id;
        PhotoStorage.UploadTarget target = storage.prepareUpload(key, req.contentType(), req.sizeBytes());
        jdbc.sql("INSERT INTO thread_photo(id, owner_subject, support_request_id, content_type, size_bytes, storage_key) VALUES (:id, :o, :s, :c, :z, :k)")
                .param("id", id).param("o", owner).param("s", supportId).param("c", req.contentType()).param("z", req.sizeBytes()).param("k", key).update();
        var p = photo(id).orElseThrow();
        return new ThreadPhotoUpload(new ThreadPhotoView(p.id(), p.contentType(), p.sizeBytes(), p.status(), p.createdAt()), target.url(), target.expiresAt().toString());
    }

    private Optional<PhotoRow> photo(UUID id) {
        return jdbc.sql("SELECT id, owner_subject, content_type, size_bytes, storage_key, status, created_at FROM thread_photo WHERE id = :id")
                .param("id", id).query((rs, n) -> photoRow(rs)).optional();
    }

    /** Becomes `uploaded` only after storage holds an object of the announced size and image type. Idempotent. */
    @Transactional
    ThreadPhotoView confirmPhoto(String owner, UUID supportId, UUID photoId) {
        own(owner, supportId);
        var p = jdbc.sql("SELECT id, owner_subject, content_type, size_bytes, storage_key, status, created_at FROM thread_photo WHERE id = :id AND owner_subject = :o AND support_request_id = :s")
                .param("id", photoId).param("o", owner).param("s", supportId).query((rs, n) -> photoRow(rs)).optional()
                .orElseThrow(this::photoNotFound);
        if (!"uploaded".equals(p.status())) {
            if (!storage.confirmUpload(p.storageKey(), p.contentType(), p.sizeBytes())) {
                throw new ApiException(HttpStatus.CONFLICT, "not_uploaded", "The file has not reached storage yet");
            }
            jdbc.sql("UPDATE thread_photo SET status = 'uploaded', uploaded_at = current_timestamp WHERE id = :id AND status = 'requested'")
                    .param("id", photoId).update();
        }
        var done = photo(photoId).orElseThrow();
        return new ThreadPhotoView(done.id(), done.contentType(), done.sizeBytes(), done.status(), done.createdAt());
    }

    PhotoViewUrl photoUrl(String owner, UUID supportId, UUID photoId) {
        own(owner, supportId);
        String key = jdbc.sql("SELECT storage_key FROM thread_photo WHERE id = :id AND support_request_id = :s AND status = 'uploaded'")
                .param("id", photoId).param("s", supportId).query(String.class).optional().orElseThrow(this::photoNotFound);
        PhotoStorage.UploadTarget t = storage.viewUrl(key);
        return new PhotoViewUrl(t.url(), t.expiresAt().toString());
    }

    PhotoViewUrl controlPhotoUrl(UUID supportId, UUID photoId) {
        requireExists(supportId);
        String key = jdbc.sql("SELECT storage_key FROM thread_photo WHERE id = :id AND support_request_id = :s AND status = 'uploaded'")
                .param("id", photoId).param("s", supportId).query(String.class).optional().orElseThrow(this::photoNotFound);
        PhotoStorage.UploadTarget t = storage.viewUrl(key);
        return new PhotoViewUrl(t.url(), t.expiresAt().toString());
    }
}
