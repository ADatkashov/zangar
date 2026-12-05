package com.zangar.homeservices.booking;

import com.zangar.homeservices.web.ApiException;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpStatus;

@Configuration
class PhotoStorageConfig {
    /** Default (provider `none`): every photo operation that needs storage is refused, never faked. */
    @Bean
    @ConditionalOnProperty(name = "zangar.photos.provider", havingValue = "none", matchIfMissing = true)
    PhotoStorage notConfiguredPhotoStorage() { return new NotConfiguredPhotoStorage(); }

    static final class NotConfiguredPhotoStorage implements PhotoStorage {
        @Override public UploadTarget prepareUpload(String key, String contentType, long sizeBytes) {
            throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "storage_not_configured", "Photo storage is not enabled in this environment");
        }
        @Override public boolean exists(String key, long sizeBytes) { return false; }
    }
}
