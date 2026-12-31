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

    @Test
    void readsTheWholeObjectWithABoundedRange() throws Exception {
        byte[] object = new byte[100];
        var server = com.sun.net.httpserver.HttpServer.create(new java.net.InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/", exchange -> {
            if (exchange.getRequestURI().getPath().endsWith("missing")) {
                exchange.sendResponseHeaders(404, -1);
            } else {
                String range = exchange.getRequestHeaders().getFirst("Range"); // "bytes=0-n"
                int length = Math.min(object.length, Integer.parseInt(range.substring(range.indexOf('-') + 1)) + 1);
                exchange.sendResponseHeaders(206, length);
                exchange.getResponseBody().write(object, 0, length);
            }
            exchange.close();
        });
        server.start();
        try {
            var local = new S3PhotoStorage("http://127.0.0.1:" + server.getAddress().getPort(), "auto", "beauty-dev",
                    "access", "secret", true, Duration.ofMinutes(5), Clock.systemUTC());
            assertThat(local.readImage("a/big", object.length)).isEqualTo(object);
            assertThat(local.readImage("a/big", object.length + 1)).as("shorter than announced").isNull();
            assertThat(local.readImage("a/missing", 10)).isNull();
        } finally {
            server.stop(0);
        }
    }
}
