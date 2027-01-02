package com.zangar.homeservices.media.infrastructure;

import com.sun.net.httpserver.HttpServer;
import com.zangar.homeservices.media.domain.PhotoStorage;
import java.net.InetSocketAddress;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

/** Unit tests of the SigV4 signer (published AWS vector) and the S3 adapter against an in-process fake S3 (no network). */
class S3PhotoStorageTest {
    // Same package as the adapter is required for the package-private classes; see the bridge below.
    HttpServer server;
    final Map<String, byte[]> objects = new ConcurrentHashMap<>();
    volatile String lastAuth;
    volatile int forcedStatus;

    @BeforeEach void start() throws Exception {
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/", ex -> {
            lastAuth = ex.getRequestHeaders().getFirst("Authorization");
            byte[] body = objects.get(ex.getRequestURI().getPath());
            if (forcedStatus != 0) { ex.sendResponseHeaders(forcedStatus, -1); ex.close(); return; }
            if (body == null || lastAuth == null || !lastAuth.startsWith("AWS4-HMAC-SHA256 Credential=AKIATEST/")) {
                ex.sendResponseHeaders(body == null ? 404 : 403, -1); ex.close(); return;
            }
            if (ex.getRequestMethod().equals("HEAD")) {
                ex.getResponseHeaders().set("Content-Length", Integer.toString(body.length));
                ex.sendResponseHeaders(200, -1);
            } else {
                String range = ex.getRequestHeaders().getFirst("Range"); // "bytes=0-n"
                int wanted = Integer.parseInt(range.substring(range.indexOf('-') + 1)) + 1;
                byte[] part = java.util.Arrays.copyOf(body, Math.min(body.length, wanted));
                ex.sendResponseHeaders(206, part.length);
                ex.getResponseBody().write(part);
            }
            ex.close();
        });
        server.start();
    }

    @AfterEach void stop() { server.stop(0); }

    @Test void signerMatchesPublishedAwsPresignedGetVector() {
        String q = S3TestBridge.presign("AKIAIOSFODNN7EXAMPLE", "wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY", "us-east-1", "GET",
                "examplebucket.s3.amazonaws.com", "/test.txt", Map.of(), 86400, Instant.parse("2013-05-24T00:00:00Z"));
        assertThat(q).endsWith("X-Amz-Signature=aeeed9bbccd4d02ee5c0109b86d86835f995330da4c265957d157751f604d404");
        assertThat(q).contains("X-Amz-Credential=AKIAIOSFODNN7EXAMPLE%2F20130524%2Fus-east-1%2Fs3%2Faws4_request");
    }

    private Object storage() {
        return S3TestBridge.create("http://127.0.0.1:" + server.getAddress().getPort(), "AKIATEST", "secret-value-123",
                Clock.fixed(Instant.parse("2026-12-07T10:00:00Z"), ZoneOffset.UTC), Duration.ofMinutes(5));
    }

    @Test void presignedUploadIsShortLivedPrivateAndNeverContainsTheSecret() {
        var target = S3TestBridge.prepare(storage(), "bookings/b1/p1", "image/jpeg", 1000);
        assertThat(target.url()).startsWith("http://127.0.0.1:" + server.getAddress().getPort() + "/zangar-photos/bookings/b1/p1?X-Amz-Algorithm=AWS4-HMAC-SHA256");
        assertThat(target.url()).contains("X-Amz-Expires=300").contains("X-Amz-SignedHeaders=content-length%3Bcontent-type%3Bhost").doesNotContain("secret-value-123");
        assertThat(target.expiresAt()).isEqualTo(Instant.parse("2026-12-07T10:05:00Z"));
    }

    @Test void presignedUploadSignsTheAnnouncedContentLength() {
        var small = S3TestBridge.prepare(storage(), "bookings/b1/p1", "image/jpeg", 1000);
        var large = S3TestBridge.prepare(storage(), "bookings/b1/p1", "image/jpeg", 2000);
        // A different announced size must change the signature, so the bucket refuses a body of another length.
        assertThat(small.url().substring(small.url().indexOf("X-Amz-Signature=")))
                .isNotEqualTo(large.url().substring(large.url().indexOf("X-Amz-Signature=")));
    }

    @Test void viewUrlIsASignedShortLivedGet() {
        var t = ((PhotoStorage) storage()).viewUrl("bookings/b1/p1");
        assertThat(t.url()).contains("/zangar-photos/bookings/b1/p1?X-Amz-Algorithm=AWS4-HMAC-SHA256").contains("X-Amz-SignedHeaders=host&")
                .doesNotContain("secret-value-123");
        assertThat(t.expiresAt()).isEqualTo(Instant.parse("2026-12-07T10:05:00Z"));
    }

    private static final byte[] JPEG = {(byte) 0xFF, (byte) 0xD8, (byte) 0xFF, (byte) 0xE0, 0, 16, 'J', 'F', 'I', 'F', 0, 1};

    @Test void confirmAcceptsRealImageOfAnnouncedSizeAndRejectsEverythingElse() {
        objects.put("/zangar-photos/bookings/b1/ok", JPEG);
        objects.put("/zangar-photos/bookings/b1/text", "<html>not an image at all</html>".getBytes());
        var s = storage();
        assertThat(S3TestBridge.confirm(s, "bookings/b1/ok", "image/jpeg", JPEG.length)).isTrue();
        assertThat(S3TestBridge.confirm(s, "bookings/b1/ok", "image/jpeg", JPEG.length + 1)).as("size mismatch").isFalse();
        assertThat(S3TestBridge.confirm(s, "bookings/b1/ok", "image/png", JPEG.length)).as("declared type differs from content").isFalse();
        assertThat(S3TestBridge.confirm(s, "bookings/b1/text", "image/jpeg", 33)).as("declared jpeg is html").isFalse();
        assertThat(S3TestBridge.confirm(s, "bookings/b1/missing", "image/jpeg", 10)).as("never uploaded").isFalse();
        assertThat(lastAuth).startsWith("AWS4-HMAC-SHA256 Credential=AKIATEST/20261207/us-east-1/s3/aws4_request");
    }

    @Test void readsTheWholeObjectAndReportsAbsence() {
        byte[] big = java.util.Arrays.copyOf(JPEG, 100);
        objects.put("/zangar-photos/bookings/b1/big", big);
        var s = (PhotoStorage) storage();
        assertThat(s.readImage("bookings/b1/big", big.length)).isEqualTo(big);
        assertThat(s.readImage("bookings/b1/big", big.length + 1)).as("shorter than announced").isNull();
        assertThat(s.readImage("bookings/b1/missing", 10)).isNull();
        assertThat(s.holds("bookings/b1/big")).isTrue();
        assertThat(s.holds("bookings/b1/missing")).isFalse();
    }

    @Test void storageOutageIsReportedAs503NotAsUploaded() {
        forcedStatus = 500;
        assertThatThrownBy(() -> S3TestBridge.confirm(storage(), "bookings/b1/x", "image/jpeg", 10))
                .hasMessageContaining("temporarily unavailable");
    }
}
