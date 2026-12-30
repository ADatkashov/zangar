package com.zangar.homeservices.media.domain;

import java.time.Instant;

/**
 * Object storage for photo evidence. No provider is approved yet, so the only production implementation is
 * {@link NotConfiguredPhotoStorage}, which refuses honestly (503 storage_not_configured); a real provider is added behind
 * {@code zangar.photos.provider} once the owner approves one. Nothing here ever pretends an upload succeeded.
 */
public interface PhotoStorage {
    /** A short-lived URL the client uploads the bytes to with HTTP PUT. */
    record UploadTarget(String url, Instant expiresAt) {}

    /** @throws com.zangar.homeservices.web.ApiException 503 when no provider is configured */
    UploadTarget prepareUpload(String key, String contentType, long sizeBytes);

    /** Server-side upload of an already validated image. */
    default void putImage(String key, String contentType, byte[] bytes) {
        throw new com.zangar.homeservices.web.ApiException(org.springframework.http.HttpStatus.SERVICE_UNAVAILABLE,
                "storage_not_configured", "Photo storage is not enabled in this environment");
    }

    /** Remove a previously stored object. A missing object is already removed. */
    default void deleteImage(String key) {
        throw new com.zangar.homeservices.web.ApiException(org.springframework.http.HttpStatus.SERVICE_UNAVAILABLE,
                "storage_not_configured", "Photo storage is not enabled in this environment");
    }

    /** Ends the key of the copy without metadata that a confirmation stores next to the upload key. */
    String SEALED_SUFFIX = ".clean";

    /**
     * Remove a photo together with the other object of its pair (uploaded file and cleaned copy), so nothing of a removed
     * record stays behind when an earlier confirmation was interrupted or the upload link was used again.
     */
    default void deletePhoto(String key) {
        deleteImage(key);
        deleteImage(key.endsWith(SEALED_SUFFIX) ? key.substring(0, key.length() - SEALED_SUFFIX.length()) : key + SEALED_SUFFIX);
    }

    /** A short-lived URL to read one object (HTTP GET). The bucket stays private; callers authorise before asking. */
    default UploadTarget viewUrl(String key) {
        throw new com.zangar.homeservices.web.ApiException(org.springframework.http.HttpStatus.SERVICE_UNAVAILABLE, "storage_not_configured", "Photo storage is not enabled in this environment");
    }

    /** True when the implementation can read objects back; only then are uploads copied without their metadata. */
    default boolean contentAccess() { return false; }

    /** The whole object of the announced size, or null when it is not there. Only with {@link #contentAccess}. */
    default byte[] readImage(String key, long sizeBytes) { return null; }

    /** True when an object is stored under this key, whatever its size. Only with {@link #contentAccess}. */
    default boolean holds(String key) { return false; }

    /** True only when the object really exists in storage with the announced size. */
    boolean exists(String key, long sizeBytes);

    /**
     * Confirms an upload: the object exists with the announced size AND its leading bytes really are an image of the announced
     * type (the declared Content-Type alone is never trusted). Implementations without content access fall back to {@link #exists}.
     */
    default boolean confirmUpload(String key, String contentType, long sizeBytes) { return exists(key, sizeBytes); }
}
