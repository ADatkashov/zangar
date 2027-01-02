package com.zangar.beauty.media.application;

import com.zangar.beauty.media.domain.ImageMetadata;
import com.zangar.beauty.media.domain.PhotoStorage;
import com.zangar.beauty.web.ApiException;
import java.util.concurrent.Semaphore;
import java.util.concurrent.TimeUnit;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/**
 * Confirmation of a presigned upload. The object that is served afterwards is a copy without location and device metadata,
 * stored under a key no upload URL was ever issued for; the uploaded original is removed once the row points at the copy.
 * The copy's key is derived from the upload key, so a repeated or concurrent confirmation finds the same object.
 */
@Component
public class SealedUploads {
    private static final Logger log = LoggerFactory.getLogger(SealedUploads.class);
    /** Each running copy holds the image twice in memory (at most 10 MiB each). */
    private static final int CONCURRENT = 2;

    private final PhotoStorage storage;
    private final Semaphore slots = new Semaphore(CONCURRENT);

    SealedUploads(PhotoStorage storage) {
        this.storage = storage;
    }

    /**
     * The key to record and serve from now on, or null when the announced object is not in storage. Storage without content access keeps the uploaded key.
     *
     * @throws ApiException 409 for a file too damaged to be cleaned, 503 when storage fails or too many copies are running;
     *                      the uploaded object stays, so the confirmation can be repeated
     */
    public String seal(String key, String contentType, long sizeBytes) {
        if (!storage.contentAccess()) return storage.confirmUpload(key, contentType, sizeBytes) ? key : null;
        String sealed = key + PhotoStorage.SEALED_SUFFIX; // upload keys end in a UUID or a hex revision
        if (!storage.confirmUpload(key, contentType, sizeBytes)) return alreadySealed(sealed);
        acquireSlot();
        try {
            byte[] original = storage.readImage(key, sizeBytes);
            if (original == null) return alreadySealed(sealed);
            storage.putImage(sealed, contentType, clean(original));
        } finally {
            slots.release();
        }
        discardAfterCommit(key);
        return sealed;
    }

    private String alreadySealed(String sealed) {
        return storage.holds(sealed) ? sealed : null;
    }

    private static byte[] clean(byte[] original) {
        try {
            return ImageMetadata.strip(original);
        } catch (IllegalArgumentException e) {
            throw new ApiException(HttpStatus.CONFLICT, "not_uploaded", "The file is not a readable image");
        }
    }

    private void acquireSlot() {
        try {
            if (slots.tryAcquire(1, TimeUnit.SECONDS)) return; // the caller holds a database connection: fail early
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        }
        throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "storage_unavailable", "Photo storage is temporarily unavailable");
    }

    private void discardAfterCommit(String key) {
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            discard(key);
            return;
        }
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override public void afterCommit() {
                discard(key);
            }
        });
    }

    private void discard(String key) {
        try {
            storage.deleteImage(key);
        } catch (RuntimeException e) {
            log.warn("could not remove an uploaded original"); // never served: the row points at the cleaned copy
        }
    }
}
