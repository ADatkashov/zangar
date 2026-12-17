package com.zangar.beauty.media;

import java.time.Instant;

/**
 * Private object storage for Beauty catalog media. The default provider refuses honestly
 * (503 storage_not_configured); an S3-compatible provider is selected by env config.
 */
public interface PhotoStorage {
    record UploadTarget(String url, Instant expiresAt) {}

    UploadTarget prepareUpload(String key, String contentType, long sizeBytes);

    UploadTarget viewUrl(String key);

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

    boolean exists(String key, long sizeBytes);

    default boolean confirmUpload(String key, String contentType, long sizeBytes) {
        return exists(key, sizeBytes);
    }
}
