package com.zangar.homeservices.support.application;

import com.zangar.homeservices.AfterCommit;
import com.zangar.homeservices.booking.application.Dtos.PhotoViewUrl;
import com.zangar.homeservices.booking.application.Dtos.RequestThreadPhoto;
import com.zangar.homeservices.booking.application.Dtos.ThreadPhotoUpload;
import com.zangar.homeservices.booking.application.Dtos.ThreadPhotoView;
import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.util.Optional;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class SupportPhotoService {
    private static final Logger log = LoggerFactory.getLogger(SupportPhotoService.class);
    static final int MAX_THREAD_PHOTOS = 5;
    private static final int MAX_PENDING_PHOTOS_PER_OWNER = 25;
    private static final Duration THREAD_PHOTO_TTL = Duration.ofHours(24);

    private final JdbcClient jdbc;
    private final PhotoStorage storage;
    private final Clock clock;
    private final SupportService requests;

    public SupportPhotoService(JdbcClient jdbc, PhotoStorage storage, Clock clock, SupportService requests) {
        this.requests = requests;
        this.jdbc = jdbc;
        this.storage = storage;
        this.clock = clock;
    }

    /**
     * For photo reservations only: true when the request does not exist yet, so photos can be uploaded
     * against the client-generated id before creation (attachments at creation). An existing request owned
     * by someone else is indistinguishable from a missing one (404), exactly like own().
     */
    private boolean ownOrPending(String owner, UUID supportId) {
        var existing = jdbc.sql("SELECT owner_subject FROM support_request WHERE id = :id").param("id", supportId).query(String.class).optional();
        if (existing.isPresent() && !existing.get().equals(owner)) throw SupportService.notFound();
        return existing.isEmpty();
    }

    private ApiException photoNotFound() { return new ApiException(HttpStatus.NOT_FOUND, "photo_not_found", "Photo not found"); }

    private void removeObject(String key, UUID id) {
        AfterCommit.run(() -> {
            try {
                storage.deleteImage(key);
            } catch (RuntimeException e) {
                log.warn("could not remove abandoned support thread photo object {}", id);
            }
        });
    }

    /** Reserves a thread photo against the caller's own support request (or its client-generated id before creation); nothing stored without a provider (503). */
    @Transactional
    public ThreadPhotoUpload requestPhoto(String owner, UUID supportId, RequestThreadPhoto req) {
        boolean pending = ownOrPending(owner, supportId);
        var stale = jdbc.sql("SELECT id, owner_subject, content_type, size_bytes, storage_key, status, created_at FROM thread_photo WHERE owner_subject = :o AND support_request_id = :s AND support_message_id IS NULL "
                        + (pending ? "" : "AND status = 'requested' ") + "AND created_at < :before")
                .param("o", owner).param("s", supportId).param("before", java.sql.Timestamp.from(clock.instant().minus(THREAD_PHOTO_TTL)))
                .query((rs, n) -> SupportPhotoRow.read(rs)).list();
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
        if (pending) {
            // Reserve-before-create must not become unbounded storage: cap the owner's unattached support reservations.
            long mine = jdbc.sql("SELECT count(*) FROM thread_photo WHERE owner_subject = :o AND support_message_id IS NULL AND dispute_message_id IS NULL")
                    .param("o", owner).query(Long.class).single();
            if (mine >= MAX_PENDING_PHOTOS_PER_OWNER) {
                throw new ApiException(HttpStatus.CONFLICT, "photo_limit", "Too many unattached photos; finish or abandon the current appeal first");
            }
        }
        UUID id = UUID.randomUUID();
        String key = "support-photos/" + supportId + "/" + id;
        PhotoStorage.UploadTarget target = storage.prepareUpload(key, req.contentType(), req.sizeBytes());
        jdbc.sql("INSERT INTO thread_photo(id, owner_subject, support_request_id, content_type, size_bytes, storage_key) VALUES (:id, :o, :s, :c, :z, :k)")
                .param("id", id).param("o", owner).param("s", supportId).param("c", req.contentType()).param("z", req.sizeBytes()).param("k", key).update();
        var p = photo(id).orElseThrow();
        return new ThreadPhotoUpload(new ThreadPhotoView(p.id(), p.contentType(), p.sizeBytes(), p.status(), p.createdAt()), target.url(), target.expiresAt().toString());
    }

    private Optional<SupportPhotoRow> photo(UUID id) {
        return jdbc.sql("SELECT id, owner_subject, content_type, size_bytes, storage_key, status, created_at FROM thread_photo WHERE id = :id")
                .param("id", id).query((rs, n) -> SupportPhotoRow.read(rs)).optional();
    }

    /** Becomes `uploaded` only after storage holds an object of the announced size and image type. Idempotent. */
    @Transactional
    public ThreadPhotoView confirmPhoto(String owner, UUID supportId, UUID photoId) {
        ownOrPending(owner, supportId);
        var p = jdbc.sql("SELECT id, owner_subject, content_type, size_bytes, storage_key, status, created_at FROM thread_photo WHERE id = :id AND owner_subject = :o AND support_request_id = :s")
                .param("id", photoId).param("o", owner).param("s", supportId).query((rs, n) -> SupportPhotoRow.read(rs)).optional()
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

    public PhotoViewUrl photoUrl(String owner, UUID supportId, UUID photoId) {
        ownOrPending(owner, supportId);
        return uploadedPhotoUrl(supportId, photoId);
    }

    public PhotoViewUrl controlPhotoUrl(UUID supportId, UUID photoId) {
        requests.requireExists(supportId);
        return uploadedPhotoUrl(supportId, photoId);
    }

    private PhotoViewUrl uploadedPhotoUrl(UUID supportId, UUID photoId) {
        String key = jdbc.sql("SELECT storage_key FROM thread_photo WHERE id = :id AND support_request_id = :s AND status = 'uploaded'")
                .param("id", photoId).param("s", supportId).query(String.class).optional().orElseThrow(this::photoNotFound);
        PhotoStorage.UploadTarget t = storage.viewUrl(key);
        return new PhotoViewUrl(t.url(), t.expiresAt().toString());
    }
}
