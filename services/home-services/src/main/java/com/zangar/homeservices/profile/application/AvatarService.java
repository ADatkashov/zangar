package com.zangar.homeservices.profile.application;

import com.zangar.homeservices.AfterCommit;
import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.profile.api.client.AvatarController.AvatarInput;
import com.zangar.homeservices.profile.api.client.AvatarController.AvatarUpload;
import com.zangar.homeservices.profile.application.ProfileViews.ProfileView;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** A new upload does not touch the current avatar until it is confirmed. */
@Service
public class AvatarService {
    private static final Logger log = LoggerFactory.getLogger(AvatarService.class);

    private final JdbcClient jdbc;
    private final PhotoStorage storage;
    private final ProfileViews profiles;

    public AvatarService(JdbcClient jdbc, PhotoStorage storage, ProfileViews profiles) {
        this.jdbc = jdbc;
        this.storage = storage;
        this.profiles = profiles;
    }

    private record Avatar(UUID id, String contentType, int sizeBytes, String storageKey, String status) {}

    @Transactional
    public AvatarUpload request(String subject, AvatarInput in) {
        lock(subject);
        UUID id = UUID.randomUUID();
        String key = "avatars/" + id;
        PhotoStorage.UploadTarget target = storage.prepareUpload(key, in.contentType(), in.sizeBytes()); // 503: nothing changed
        remove(rows(subject, "requested"));
        jdbc.sql("INSERT INTO user_avatar(id, subject, content_type, size_bytes, storage_key) VALUES (:id, :s, :c, :n, :k)")
                .param("id", id).param("s", subject).param("c", in.contentType()).param("n", in.sizeBytes()).param("k", key).update();
        return new AvatarUpload(id, target.url(), target.expiresAt().toString());
    }

    /** Becomes the avatar only after storage holds an image of the announced size and type. Idempotent. */
    @Transactional
    public ProfileView confirm(String subject, UUID id) {
        lock(subject);
        Avatar a = rows(subject, null).stream().filter(x -> x.id().equals(id)).findFirst()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "photo_not_found", "Photo not found"));
        if (!"uploaded".equals(a.status())) {
            if (!storage.confirmUpload(a.storageKey(), a.contentType(), a.sizeBytes())) {
                throw new ApiException(HttpStatus.CONFLICT, "not_uploaded", "The file has not reached storage yet");
            }
            remove(rows(subject, "uploaded"));
            jdbc.sql("UPDATE user_avatar SET status = 'uploaded' WHERE id = :id").param("id", id).update();
        }
        return profiles.of(subject);
    }

    @Transactional
    public void delete(String subject) {
        lock(subject);
        remove(rows(subject, null));
    }

    private void lock(String subject) {
        jdbc.sql("SELECT pg_advisory_xact_lock(hashtextextended(:k, 0))").param("k", "avatar:" + subject).query(Object.class).optional();
    }

    private List<Avatar> rows(String subject, String status) {
        return jdbc.sql("SELECT id, content_type, size_bytes, storage_key, status FROM user_avatar WHERE subject = :s"
                        + (status == null ? "" : " AND status = :st"))
                .param("s", subject).param("st", status)
                .query((rs, n) -> new Avatar(rs.getObject(1, UUID.class), rs.getString(2), rs.getInt(3), rs.getString(4), rs.getString(5))).list();
    }

    private void remove(List<Avatar> avatars) {
        for (Avatar a : avatars) {
            jdbc.sql("DELETE FROM user_avatar WHERE id = :id").param("id", a.id()).update();
            AfterCommit.run(() -> {
                try {
                    storage.deleteImage(a.storageKey());
                } catch (RuntimeException e) {
                    log.warn("could not remove replaced avatar object {}", a.id()); // the row is gone; a leftover object is never served
                }
            });
        }
    }
}
