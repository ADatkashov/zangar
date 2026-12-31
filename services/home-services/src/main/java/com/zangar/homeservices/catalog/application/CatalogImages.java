package com.zangar.homeservices.catalog.application;

import com.zangar.homeservices.catalog.application.ImageUploads.ImageSpec;
import com.zangar.homeservices.catalog.application.ImageUploads.ImageUpload;
import com.zangar.homeservices.media.application.SealedUploads;
import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.web.ApiException;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/**
 * Catalog images in the private object-storage bucket. Two steps like evidence photos: ask for an upload URL, PUT the bytes, then
 * confirm; the image becomes visible only after the storage confirms the object. The server picks the key; the client never chooses a path.
 */
@Component
public class CatalogImages {
    private static final Logger log = LoggerFactory.getLogger(CatalogImages.class);

    private final PhotoStorage storage;

    private final SealedUploads uploads;

    CatalogImages(PhotoStorage storage, SealedUploads uploads) {
        this.storage = storage;
        this.uploads = uploads;
    }

    /** Short-lived read URL; null when storage is not enabled or the key is absent, never a made-up URL. */
    public String url(String key) {
        if (key == null) return null;
        try {
            return storage.viewUrl(key).url();
        } catch (ApiException e) {
            log.info("catalog image unavailable error={}", e.getClass().getSimpleName());
            return null;
        }
    }

    public ImageUpload prepare(String base, ImageSpec spec) {
        String revision = UUID.randomUUID().toString().replace("-", "").substring(0, 12);
        PhotoStorage.UploadTarget t = storage.prepareUpload(base + "/" + revision, spec.contentType(), spec.sizeBytes());
        return new ImageUpload(t.url(), t.expiresAt().toString(), revision);
    }

    /** Returns the key of the uploaded object once storage holds it; the published image_key changes only after this succeeds. */
    public String confirm(String base, ImageSpec spec) {
        if (spec.revision() == null) throw new ApiException(HttpStatus.BAD_REQUEST, "revision_required", "Confirm with the revision returned by the upload request");
        String key = uploads.seal(base + "/" + spec.revision(), spec.contentType(), spec.sizeBytes());
        if (key == null) {
            throw new ApiException(HttpStatus.CONFLICT, "not_uploaded", "The file has not reached storage yet");
        }
        return key;
    }
}
