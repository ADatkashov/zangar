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
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** A new upload does not touch the current avatar until it is confirmed. */
@Service
public class AvatarService {
    private static final Logger log = LoggerFactory.getLogger(AvatarService.class);

    private final AvatarRepository avatars;
    private final PhotoStorage storage;
    private final SealedUploads uploads;
    private final ProfileViews profiles;

    private final GlobalSync global;

    public AvatarService(AvatarRepository avatars, PhotoStorage storage, ProfileViews profiles, SealedUploads uploads,
            GlobalSync global) {
        this.global = global;
        this.uploads = uploads;
        this.avatars = avatars;
        this.storage = storage;
        this.profiles = profiles;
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

    /** Becomes the avatar only after storage holds an image of the announced size and type. Idempotent. */
    @Transactional
    public ProfileView confirm(String subject, UUID id) {
        avatars.lock(subject);
        Avatar a = avatars.rows(subject, null).stream().filter(x -> x.id().equals(id)).findFirst()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "photo_not_found", "Photo not found"));
        if (!"uploaded".equals(a.status())) {
            String key = uploads.seal(a.storageKey(), a.contentType(), a.sizeBytes());
            if (key == null) {
                throw new ApiException(HttpStatus.CONFLICT, "not_uploaded", "The file has not reached storage yet");
            }
            remove(avatars.rows(subject, "uploaded"));
            avatars.markUploaded(id, key);
            global.changed(GlobalSync.Record.PROFILE, subject);
        }
        return profiles.of(subject);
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
            AfterCommit.run(() -> {
                try {
                    storage.deletePhoto(a.storageKey());
                } catch (RuntimeException e) {
                    log.warn("could not remove replaced avatar object {}", a.id()); // the row is gone; a leftover object is never served
                }
            });
        }
    }
}
