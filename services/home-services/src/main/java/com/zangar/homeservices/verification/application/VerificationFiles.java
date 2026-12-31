package com.zangar.homeservices.verification.application;

import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.verification.infrastructure.VerificationRepository;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;

/**
 * Objects that must not stay in the bucket: uploads never confirmed (they still carry their metadata) and originals an
 * upload link wrote again after confirmation.
 */
@Component
class VerificationFiles {
    private static final Logger log = LoggerFactory.getLogger(VerificationFiles.class);

    private final VerificationRepository requests;
    private final PhotoStorage storage;

    VerificationFiles(VerificationRepository requests, PhotoStorage storage) {
        this.requests = requests;
        this.storage = storage;
    }

    /** Drops unconfirmed uploads of a request that takes no more of them. A storage failure aborts the caller. */
    void dropUnconfirmed(UUID request) {
        requests.stored(request).stream().filter(d -> !d.confirmed()).forEach(d -> {
            storage.deletePhoto(d.storageKey());
            requests.deleteDocument(d.id());
        });
    }

    /** Best effort: the original is never served, so a failure here does not stop a decision. */
    void dropOriginals(UUID request) {
        requests.stored(request).stream().map(d -> d.storageKey()).filter(k -> k.endsWith(PhotoStorage.SEALED_SUFFIX))
                .forEach(k -> {
                    try {
                        storage.deleteImage(k.substring(0, k.length() - PhotoStorage.SEALED_SUFFIX.length()));
                    } catch (RuntimeException e) {
                        log.warn("could not remove an uploaded verification original");
                    }
                });
    }
}
