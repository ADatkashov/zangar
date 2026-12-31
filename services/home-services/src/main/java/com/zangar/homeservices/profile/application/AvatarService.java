package com.zangar.homeservices.profile.application;

import com.zangar.homeservices.shared.GlobalSync;
import com.zangar.homeservices.AfterCommit;
import com.zangar.homeservices.media.application.SealedUploads;
import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.profile.application.AvatarModels.AvatarInput;
import com.zangar.homeservices.profile.application.AvatarModels.AvatarUpload;
import com.zangar.homeservices.profile.application.ProfileViews.ProfileView;
import com.zangar.homeservices.profile.infrastructure.AvatarRepository;
import com.zangar.homeservices.profile.infrastructure.AvatarRepository.Avatar;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/** A new upload does not touch the current avatar until it is confirmed. */
@Service
public class AvatarService {
    private static final Logger log = LoggerFactory.getLogger(AvatarService.class);

    private final AvatarRepository avatars;
    private final PhotoStorage storage;
    private final SealedUploads uploads;
    private final ProfileViews profiles;
    private final TransactionTemplate tx;

    private final GlobalSync global;

    public AvatarService(AvatarRepository avatars, PhotoStorage storage, ProfileViews profiles, SealedUploads uploads,
            GlobalSync global, PlatformTransactionManager transactions) {
        this.global = global;
        this.uploads = uploads;
        this.avatars = avatars;
        this.storage = storage;
        this.profiles = profiles;
        this.tx = new TransactionTemplate(transactions);
    }

    @Transactional
    public AvatarUpload request(String subject, AvatarInput in) {
        avatars.lock(subject);
        UUID id = UUID.randomUUID();
        String key = "avatars/" + id;
        PhotoStorage.UploadTarget target = storage.prepareUpload(key, in.contentType(), in.sizeBytes()); // 503: nothing changed
        remove(avatars.rows(subject, "requested"));
        avatars.insert(id, subject, in.contentType(), in.sizeBytes(), key);
        return new AvatarUpload(id, target.url(), target.expiresAt().toString());
    }

    /**
     * Becomes the avatar only after storage holds an image of the announced size and type. Idempotent. The image is
     * copied before the transaction, so no pooled connection waits on storage.
     */
    public ProfileView confirm(String subject, UUID id) {
        Avatar a = row(subject, id).orElseThrow(AvatarService::photoNotFound);
        if (!"uploaded".equals(a.status())) {
            String key = uploads.seal(a.storageKey(), a.contentType(), a.sizeBytes());
            if (key == null) {
                throw new ApiException(HttpStatus.CONFLICT, "not_uploaded", "The file has not reached storage yet");
            }
            if (!tx.execute(status -> adopt(subject, id, key))) {
                deleteObject(a); // the reservation was replaced or deleted while the image was copied
                throw photoNotFound();
            }
        }
        return profiles.of(subject);
    }

    private boolean adopt(String subject, UUID id, String key) {
        avatars.lock(subject);
        var current = row(subject, id);
        if (current.isEmpty()) return false;
        if (!"uploaded".equals(current.get().status())) {
            remove(avatars.rows(subject, "uploaded"));
            avatars.markUploaded(id, key);
            global.changed(GlobalSync.Record.PROFILE, subject);
        }
        return true;
    }

    private Optional<Avatar> row(String subject, UUID id) {
        return avatars.rows(subject, null).stream().filter(x -> x.id().equals(id)).findFirst();
    }

    private static ApiException photoNotFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "photo_not_found", "Photo not found");
    }

    @Transactional
    public void delete(String subject) {
        avatars.lock(subject);
        remove(avatars.rows(subject, null));
        global.changed(GlobalSync.Record.PROFILE, subject);
    }

    private void remove(List<Avatar> replaced) {
        for (Avatar a : replaced) {
            avatars.delete(a.id());
            AfterCommit.run(() -> deleteObject(a));
        }
    }

    private void deleteObject(Avatar a) {
        try {
            storage.deletePhoto(a.storageKey());
        } catch (RuntimeException e) {
            log.warn("could not remove replaced avatar object {}", a.id()); // the row is gone; a leftover object is never served
        }
    }
}
