package com.zangar.beauty.media.infrastructure;

import com.zangar.beauty.media.domain.PhotoStorage;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import org.junit.jupiter.api.Test;

class S3PhotoStorageTest {
    private final S3PhotoStorage storage = new S3PhotoStorage(
            "https://example.r2.dev", "auto", "beauty-dev", "access", "secret", true,
            Duration.ofMinutes(5), Clock.fixed(Instant.parse("2026-12-17T00:00:00Z"), ZoneOffset.UTC));

    @Test
    void presignedPutAndGetUrlsAreSignedAndPathStyle() {
        PhotoStorage.UploadTarget put = storage.prepareUpload("catalog/services/abc/revision", "image/jpeg", 1024);
        PhotoStorage.UploadTarget get = storage.viewUrl("catalog/services/abc/revision");

        assertThat(put.url()).startsWith("https://example.r2.dev/beauty-dev/catalog/services/abc/revision?");
        assertThat(put.url()).contains("X-Amz-Signature=");
        assertThat(get.url()).startsWith("https://example.r2.dev/beauty-dev/catalog/services/abc/revision?");
        assertThat(get.url()).contains("X-Amz-Signature=");
        assertThat(put.expiresAt()).isEqualTo(Instant.parse("2026-12-17T00:05:00Z"));
    }

    @Test
    void presignedPutSignsTheAnnouncedContentLength() {
        PhotoStorage.UploadTarget small = storage.prepareUpload("catalog/services/abc/revision", "image/jpeg", 1024);
        PhotoStorage.UploadTarget large = storage.prepareUpload("catalog/services/abc/revision", "image/jpeg", 2048);

        assertThat(small.url()).contains("X-Amz-SignedHeaders=content-length%3Bcontent-type%3Bhost");
        // A different announced size must produce a different signature, so a body of another length is refused by the bucket.
        assertThat(signature(small.url())).isNotEqualTo(signature(large.url()));
    }

    private static String signature(String url) {
        return url.substring(url.indexOf("X-Amz-Signature=") + "X-Amz-Signature=".length());
    }
}
