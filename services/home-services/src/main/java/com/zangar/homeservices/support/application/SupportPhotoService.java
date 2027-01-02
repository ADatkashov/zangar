package com.zangar.homeservices.support.application;

import com.zangar.homeservices.AfterCommit;
import com.zangar.homeservices.booking.application.Dtos.PhotoViewUrl;
import com.zangar.homeservices.booking.application.Dtos.RequestThreadPhoto;
import com.zangar.homeservices.booking.application.Dtos.ThreadPhotoUpload;
import com.zangar.homeservices.booking.application.Dtos.ThreadPhotoView;
import com.zangar.homeservices.media.application.SealedUploads;
import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.support.infrastructure.SupportPhotoRepository;
import com.zangar.homeservices.support.infrastructure.SupportRequestRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class SupportPhotoService {
    private static final Logger log = LoggerFactory.getLogger(SupportPhotoService.class);
    static final int MAX_THREAD_PHOTOS = 5;
    private static final int MAX_PENDING_PHOTOS_PER_OWNER = 25;
    private static final Duration THREAD_PHOTO_TTL = Duration.ofHours(24);

    private final SupportPhotoRepository photos;
    private final SupportRequestRepository supports;
    private final PhotoStorage storage;
    private final SealedUploads uploads;
    private final Clock clock;
    private final SupportRequestService requests;

    public SupportPhotoService(SupportPhotoRepository photos, SupportRequestRepository supports, PhotoStorage storage, Clock clock,
                               SupportRequestService requests, SealedUploads uploads) {
        this.uploads = uploads;
        this.requests = requests;
        this.photos = photos;
        this.supports = supports;
        this.storage = storage;
        this.clock = clock;
    }

    /**
     * For photo reservations only: true when the request does not exist yet, so photos can be uploaded
     * against the client-generated id before creation (attachments at creation). An existing request owned
     * by someone else is indistinguishable from a missing one (404), exactly like own().
     */
    private boolean ownOrPending(String owner, UUID supportId) {
        var existing = supports.ownerOf(supportId);
        if (existing.isPresent() && !existing.get().equals(owner)) throw SupportRequestService.notFound();
        return existing.isEmpty();
    }

    private ApiException photoNotFound() { return new ApiException(HttpStatus.NOT_FOUND, "photo_not_found", "Photo not found"); }

    private void removeObject(String key, UUID id) {
        AfterCommit.run(() -> {
            try {
                storage.deletePhoto(key);
            } catch (RuntimeException e) {
                log.warn("could not remove abandoned support thread photo object");
            }
        });
    }

    /** Reserves a thread photo against the caller's own support request (or its client-generated id before creation); nothing stored without a provider (503). */
    @Transactional
    public ThreadPhotoUpload requestPhoto(String owner, UUID supportId, RequestThreadPhoto req) {
        boolean pending = ownOrPending(owner, supportId);
        var stale = photos.stale(owner, supportId, pending, java.sql.Timestamp.from(clock.instant().minus(THREAD_PHOTO_TTL)));
        for (var p : stale) {
            int deleted = photos.deleteUnattached(p.id(), owner);
            if (deleted == 1) removeObject(p.storageKey(), p.id());
        }
        long open = photos.countUnattached(owner, supportId);
        if (open >= MAX_THREAD_PHOTOS) {
            throw new ApiException(HttpStatus.CONFLICT, "photo_limit", "At most " + MAX_THREAD_PHOTOS + " unattached photos per request");
        }
        if (pending) {
            // Reserve-before-create must not become unbounded storage: cap the owner's unattached support reservations.
            long mine = photos.countUnattachedSupport(owner);
            if (mine >= MAX_PENDING_PHOTOS_PER_OWNER) {
                throw new ApiException(HttpStatus.CONFLICT, "photo_limit", "Too many unattached photos; finish or abandon the current appeal first");
            }
        }
        UUID id = UUID.randomUUID();
        String key = "support-photos/" + supportId + "/" + id;
        PhotoStorage.UploadTarget target = storage.prepareUpload(key, req.contentType(), req.sizeBytes());
        photos.insert(id, owner, supportId, req.contentType(), req.sizeBytes(), key);
        var p = photos.photo(id).orElseThrow();
        return new ThreadPhotoUpload(new ThreadPhotoView(p.id(), p.contentType(), p.sizeBytes(), p.status(), p.createdAt()), target.url(), target.expiresAt().toString());
    }

    /**
     * Becomes `uploaded` only after storage holds an object of the announced size and image type. Idempotent.
     * Not transactional: copying the image must not hold a pooled connection; the one write is conditional on `requested`.
     */
    public ThreadPhotoView confirmPhoto(String owner, UUID supportId, UUID photoId) {
        ownOrPending(owner, supportId);
        var p = photos.owned(photoId, owner, supportId)
                .orElseThrow(this::photoNotFound);
        if (!"uploaded".equals(p.status())) {
            String key = uploads.seal(p.storageKey(), p.contentType(), p.sizeBytes());
            if (key == null) {
                throw new ApiException(HttpStatus.CONFLICT, "not_uploaded", "The file has not reached storage yet");
            }
            photos.markUploaded(photoId, key);
            if (photos.photo(photoId).isEmpty()) uploads.forget(key); // removed meanwhile
        }
        var done = photos.photo(photoId).orElseThrow(this::photoNotFound); // deleted while the image was copied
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
        String key = photos.uploadedKey(photoId, supportId).orElseThrow(this::photoNotFound);
        PhotoStorage.UploadTarget t = storage.viewUrl(key);
        return new PhotoViewUrl(t.url(), t.expiresAt().toString());
    }
}
