package com.zangar.homeservices.media.infrastructure;

import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import org.springframework.beans.factory.annotation.Value;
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

    /** Provider `s3`: any S3-compatible private bucket. All settings come from the environment; nothing is hardcoded. */
    @Bean
    @ConditionalOnProperty(name = "zangar.photos.provider", havingValue = "s3")
    PhotoStorage s3PhotoStorage(@Value("${zangar.photos.s3.endpoint}") String endpoint, @Value("${zangar.photos.s3.region}") String region,
                                @Value("${zangar.photos.s3.bucket}") String bucket, @Value("${zangar.photos.s3.access-key}") String accessKey,
                                @Value("${zangar.photos.s3.secret-key}") String secretKey,
                                @Value("${zangar.photos.s3.path-style:true}") boolean pathStyle,
                                @Value("${zangar.photos.s3.upload-ttl:PT5M}") Duration ttl, Clock clock) {
        if (ttl.compareTo(Duration.ofSeconds(30)) < 0 || ttl.compareTo(Duration.ofMinutes(15)) > 0) {
            throw new IllegalStateException("zangar.photos.s3.upload-ttl must be between 30 seconds and 15 minutes");
        }
        return new S3PhotoStorage(endpoint, region, bucket, accessKey, secretKey, pathStyle, ttl, clock);
    }

    static final class NotConfiguredPhotoStorage implements PhotoStorage {
        @Override public UploadTarget prepareUpload(String key, String contentType, long sizeBytes) {
            throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "storage_not_configured", "Photo storage is not enabled in this environment");
        }
        @Override public boolean exists(String key, long sizeBytes) { return false; }
    }
}
