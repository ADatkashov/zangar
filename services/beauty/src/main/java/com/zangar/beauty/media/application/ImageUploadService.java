package com.zangar.beauty.media.application;

import com.zangar.beauty.media.domain.PhotoStorage;
import com.zangar.beauty.web.ApiException;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/**
 * Two-step catalog uploads: ask for an upload URL, PUT the bytes, then confirm. An image
 * becomes visible only after storage confirms the object. The server picks every key.
 */
@Service
public class ImageUploadService {
    private final PhotoStorage storage;
    private final SealedUploads sealed;

    public ImageUploadService(PhotoStorage storage, SealedUploads sealed) {
        this.storage = storage;
        this.sealed = sealed;
    }

    public ImageUpload prepare(String base, ImageSpec spec) {
        String revision = UUID.randomUUID().toString().replace("-", "").substring(0, 12);
        PhotoStorage.UploadTarget target = storage.prepareUpload(base + "/" + revision, spec.contentType(), spec.sizeBytes());
        return new ImageUpload(target.url(), target.expiresAt().toString(), revision);
    }

    /** Returns the key to record once storage holds the announced object: its copy without metadata where possible. */
    public String confirm(String base, ImageSpec spec) {
        if (spec.revision() == null) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "revision_required", "Confirm with the revision returned by the upload request");
        }
        String key = sealed.seal(base + "/" + spec.revision(), spec.contentType(), spec.sizeBytes());
        if (key == null) {
            throw new ApiException(HttpStatus.CONFLICT, "not_uploaded", "The file has not reached storage yet");
        }
        return key;
    }
}
