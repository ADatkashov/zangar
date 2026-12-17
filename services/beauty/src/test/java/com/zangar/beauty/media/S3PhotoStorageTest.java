package com.zangar.beauty.media;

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
}
