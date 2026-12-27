package com.zangar.beauty.media.infrastructure;

import com.zangar.beauty.media.domain.PhotoStorage;
import com.zangar.beauty.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpStatus;

@Configuration
class PhotoStorageConfig {

    @Bean
    @ConditionalOnProperty(name = "zangar.photos.provider", havingValue = "none", matchIfMissing = true)
    PhotoStorage notConfiguredPhotoStorage() {
        return new PhotoStorage() {
            @Override public UploadTarget prepareUpload(String key, String contentType, long sizeBytes) {
                throw unavailable();
            }
            @Override public UploadTarget viewUrl(String key) {
                throw unavailable();
            }
            @Override public boolean exists(String key, long sizeBytes) { return false; }
            private ApiException unavailable() {
                return new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "storage_not_configured", "Photo storage is not enabled in this environment");
            }
        };
    }

    @Bean
    @ConditionalOnProperty(name = "zangar.photos.provider", havingValue = "s3")
    PhotoStorage s3PhotoStorage(
            @Value("${zangar.photos.s3.endpoint}") String endpoint,
            @Value("${zangar.photos.s3.region}") String region,
            @Value("${zangar.photos.s3.bucket}") String bucket,
            @Value("${zangar.photos.s3.access-key}") String accessKey,
            @Value("${zangar.photos.s3.secret-key}") String secretKey,
            @Value("${zangar.photos.s3.path-style:true}") boolean pathStyle,
            @Value("${zangar.photos.s3.upload-ttl:PT5M}") Duration ttl,
            Clock clock) {
        if (endpoint.isBlank() || region.isBlank() || bucket.isBlank() || accessKey.isBlank() || secretKey.isBlank()) {
            throw new IllegalStateException("S3 photo storage requires endpoint, region, bucket, access key and secret key");
        }
        if (ttl.compareTo(Duration.ofSeconds(30)) < 0 || ttl.compareTo(Duration.ofMinutes(15)) > 0) {
            throw new IllegalStateException("zangar.photos.s3.upload-ttl must be between 30 seconds and 15 minutes");
        }
        return new S3PhotoStorage(endpoint, region, bucket, accessKey, secretKey, pathStyle, ttl, clock);
    }
}
