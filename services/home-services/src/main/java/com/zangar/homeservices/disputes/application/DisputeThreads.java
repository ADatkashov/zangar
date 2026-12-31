package com.zangar.homeservices.disputes.application;

import com.zangar.homeservices.AfterCommit;
import com.zangar.homeservices.booking.application.Dtos.PhotoViewUrl;
import com.zangar.homeservices.booking.application.Dtos.RequestThreadPhoto;
import com.zangar.homeservices.booking.application.Dtos.ThreadMessageInput;
import com.zangar.homeservices.booking.application.Dtos.ThreadMessageView;
import com.zangar.homeservices.booking.application.Dtos.ThreadPhotoUpload;
import com.zangar.homeservices.booking.application.Dtos.ThreadPhotoView;
import com.zangar.homeservices.disputes.application.DisputeViews.DisputeView;
import com.zangar.homeservices.disputes.infrastructure.DisputeRepository;
import com.zangar.homeservices.media.application.SealedUploads;
import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.util.List;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/**
 * The dispute thread (messages and their photos) every participant shares. The caller has already authorised its access to the
 * dispute and runs the transaction.
 */
@Component
public class DisputeThreads {
    private static final Logger log = LoggerFactory.getLogger(DisputeThreads.class);
    static final int MAX_THREAD_PHOTOS = 5;
    private static final Duration THREAD_PHOTO_TTL = Duration.ofHours(24);

    private final DisputeRepository repo;
    private final Clock clock;
    private final PhotoStorage storage;
    private final SealedUploads uploads;

    DisputeThreads(DisputeRepository repo, Clock clock, PhotoStorage storage, SealedUploads uploads) {
        this.uploads = uploads;
        this.repo = repo;
        this.clock = clock;
        this.storage = storage;
    }

    public static ApiException disputeNotFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "dispute_not_found", "Dispute not found");
    }

    public List<ThreadMessageView> messages(UUID disputeId) { return repo.disputeMessages(disputeId); }

    public record PostedMessage(ThreadMessageView view, boolean created) {}

    public DisputeView anyDispute(UUID disputeId) {
        return repo.dispute(disputeId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "dispute_not_found", "Dispute not found"));
    }

    public PostedMessage post(String author, String role, UUID disputeId, DisputeView d, ThreadMessageInput req) {
        String body = req.body().strip();
        List<UUID> photoIds = req.photoIds() == null ? List.of() : req.photoIds().stream().distinct().toList();
        if (req.photoIds() != null && photoIds.size() != req.photoIds().size()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_photos", "A photo is listed twice");
        }
        boolean inserted = repo.insertDisputeMessage(req.id(), disputeId, role, author, body);
        if (!inserted) {
            var existing = repo.disputeMessage(req.id())
                    .filter(m -> disputeId.equals(messageDispute(req.id())));
            if (existing.isEmpty()) {
                throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "This message id belongs to another thread");
            }
            return new PostedMessage(existing.get(), false);
        }
        if (!"open".equals(d.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The dispute is already decided");
        }
        String owner = "control".equals(role) ? null : author;
        if (!repo.attachDisputePhotos(disputeId, req.id(), owner, photoIds)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_photos", "A photo is missing, not uploaded or already used");
        }
        return new PostedMessage(repo.disputeMessage(req.id()).orElseThrow(), true);
    }

    private UUID messageDispute(UUID messageId) {
        return repo.disputeMessageDispute(messageId).orElse(null);
    }

    // ---- dispute thread photos (own silo, same reserve/confirm contract as the other photo kinds) --------------------

    private ApiException threadPhotoNotFound() { return new ApiException(HttpStatus.NOT_FOUND, "photo_not_found", "Photo not found"); }

    private void removeThreadObject(String key, UUID id) {
        AfterCommit.run(() -> {
            try {
                storage.deletePhoto(key);
            } catch (RuntimeException e) {
                log.warn("could not remove abandoned thread photo object");
            }
        });
    }

    public ThreadPhotoUpload reservePhoto(String owner, DisputeView d, UUID disputeId, RequestThreadPhoto req) {
        if (!"open".equals(d.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The dispute is already decided");
        }
        for (var stale : repo.staleDisputePhotos(owner, disputeId, clock.instant().minus(THREAD_PHOTO_TTL))) {
            if (repo.deleteOpenDisputePhoto(owner, disputeId, stale.id())) removeThreadObject(stale.storageKey(), stale.id());
        }
        if (repo.openDisputePhotos(owner, disputeId) >= MAX_THREAD_PHOTOS) {
            throw new ApiException(HttpStatus.CONFLICT, "photo_limit", "At most " + MAX_THREAD_PHOTOS + " unattached photos per dispute");
        }
        UUID id = UUID.randomUUID();
        String key = "dispute-photos/" + disputeId + "/" + id;
        PhotoStorage.UploadTarget target = storage.prepareUpload(key, req.contentType(), req.sizeBytes());
        repo.insertDisputePhoto(id, owner, disputeId, req.contentType(), req.sizeBytes(), key);
        return new ThreadPhotoUpload(DisputeRepository.threadPhotoView(repo.disputePhoto(id).orElseThrow()), target.url(), target.expiresAt().toString());
    }

    public ThreadPhotoView confirmPhoto(String owner, UUID disputeId, UUID photoId) {
        var p = repo.disputePhoto(photoId).filter(x -> x.owner().equals(owner) && disputeId.equals(photoDispute(x)))
                .orElseThrow(this::threadPhotoNotFound);
        if (!"uploaded".equals(p.status())) {
            String key = uploads.seal(p.storageKey(), p.contentType(), p.sizeBytes());
            if (key == null) {
                throw new ApiException(HttpStatus.CONFLICT, "not_uploaded", "The file has not reached storage yet");
            }
            repo.markDisputePhotoUploaded(photoId, key);
            if (repo.disputePhoto(photoId).isEmpty()) uploads.forget(key); // removed meanwhile
        }
        return DisputeRepository.threadPhotoView(repo.disputePhoto(photoId).orElseThrow(this::threadPhotoNotFound));
    }

    private UUID photoDispute(DisputeRepository.ThreadPhoto p) {
        return repo.disputePhotoDispute(p.id()).orElse(null);
    }

    public PhotoViewUrl photoUrl(UUID disputeId, UUID photoId) {
        String key = repo.uploadedDisputePhotoKey(disputeId, photoId).orElseThrow(this::threadPhotoNotFound);
        PhotoStorage.UploadTarget t = storage.viewUrl(key);
        return new PhotoViewUrl(t.url(), t.expiresAt().toString());
    }
}
