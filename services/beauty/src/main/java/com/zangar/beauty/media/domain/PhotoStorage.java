package com.zangar.beauty.media.domain;

import java.time.Instant;

/**
 * Private object storage for Beauty catalog media. The default provider refuses honestly
 * (503 storage_not_configured); an S3-compatible provider is selected by env config.
 */
public interface PhotoStorage {
    record UploadTarget(String url, Instant expiresAt) {}

    UploadTarget prepareUpload(String key, String contentType, long sizeBytes);

    UploadTarget viewUrl(String key);

    /** View URL for a stored key, or null when there is no key or storage cannot serve it. */
    default String viewUrlOrNull(String key) {
        if (key == null) return null;
        try {
            return viewUrl(key).url();
        } catch (com.zangar.beauty.web.ApiException e) {
            return null;
        }
    }

    default void putImage(String key, String contentType, byte[] bytes) {
        throw new com.zangar.beauty.web.ApiException(
                org.springframework.http.HttpStatus.SERVICE_UNAVAILABLE,
                "storage_not_configured",
                "Photo storage is not enabled in this environment");
    }

    default void deleteImage(String key) {
        throw new com.zangar.beauty.web.ApiException(
                org.springframework.http.HttpStatus.SERVICE_UNAVAILABLE,
                "storage_not_configured",
                "Photo storage is not enabled in this environment");
    }

    /** Ends the key of the copy without metadata that a confirmation stores next to the upload key. */
    String SEALED_SUFFIX = ".clean";

    /** True when the implementation can read objects back; only then are uploads copied without their metadata. */
    default boolean contentAccess() { return false; }

    /** The whole object of the announced size, or null when it is not there. Only with {@link #contentAccess}. */
    default byte[] readImage(String key, long sizeBytes) { return null; }

    /** True when an object is stored under this key, whatever its size. Only with {@link #contentAccess}. */
    default boolean holds(String key) { return false; }

    boolean exists(String key, long sizeBytes);

    default boolean confirmUpload(String key, String contentType, long sizeBytes) {
        return exists(key, sizeBytes);
    }
}
