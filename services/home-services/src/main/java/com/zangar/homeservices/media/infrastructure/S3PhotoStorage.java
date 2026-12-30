package com.zangar.homeservices.media.infrastructure;

import com.zangar.homeservices.media.domain.ImageSniffer;
import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.web.ApiException;
import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Map;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;

/**
 * S3-compatible adapter (any provider that speaks SigV4 and path-style or virtual-host URLs: AWS S3, Cloudflare R2, MinIO, ...).
 * The bucket stays private: uploads use short-lived presigned PUT URLs bound to the announced Content-Type; confirmation reads
 * object metadata and the first bytes with signed requests, so the server never trusts the client's claim.
 */
final class S3PhotoStorage implements PhotoStorage {
    private static final Logger log = LoggerFactory.getLogger(S3PhotoStorage.class);

    private final SigV4 signer;
    private final URI endpoint;
    private final String bucket;
    private final boolean pathStyle;
    private final Duration ttl;
    private final Clock clock;
    private final HttpClient http;

    S3PhotoStorage(String endpoint, String region, String bucket, String accessKey, String secretKey, boolean pathStyle, Duration ttl, Clock clock) {
        this.endpoint = URI.create(endpoint.endsWith("/") ? endpoint.substring(0, endpoint.length() - 1) : endpoint);
        if (this.endpoint.getHost() == null) throw new IllegalArgumentException("zangar.photos.s3.endpoint must be an absolute URL");
        this.signer = new SigV4(accessKey, secretKey, region);
        this.bucket = bucket;
        this.pathStyle = pathStyle;
        this.ttl = ttl;
        this.clock = clock;
        this.http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(3)).build();
    }

    private String host() {
        String h = endpoint.getHost() + (endpoint.getPort() > 0 ? ":" + endpoint.getPort() : "");
        return pathStyle ? h : bucket + "." + h;
    }

    private String path(String key) {
        String k = SigV4.encode(key, true);
        return pathStyle ? "/" + SigV4.encode(bucket, false) + "/" + k : "/" + k;
    }

    @Override public UploadTarget prepareUpload(String key, String contentType, long sizeBytes) {
        Instant now = clock.instant();
        String path = path(key);
        String query = signer.presignQuery("PUT", host(), path, Map.of("content-type", contentType,
                // Signed so the bucket itself refuses a body of any other length than the one announced and confirmed later.
                "content-length", Long.toString(sizeBytes)), (int) ttl.toSeconds(), now);
        return new UploadTarget(endpoint.getScheme() + "://" + host() + path + "?" + query, now.plus(ttl));
    }

    @Override public UploadTarget viewUrl(String key) {
        Instant now = clock.instant();
        String path = path(key);
        String query = signer.presignQuery("GET", host(), path, Map.of(), (int) ttl.toSeconds(), now);
        return new UploadTarget(endpoint.getScheme() + "://" + host() + path + "?" + query, now.plus(ttl));
    }

    @Override public void putImage(String key, String contentType, byte[] bytes) {
        String path = path(key);
        var headers = signer.signBody("PUT", host(), path, Map.of("content-type", contentType), clock.instant(), bytes);
        var request = HttpRequest.newBuilder(URI.create(endpoint.getScheme() + "://" + host() + path))
                .timeout(Duration.ofSeconds(10)).PUT(HttpRequest.BodyPublishers.ofByteArray(bytes));
        headers.forEach(request::header);
        int status = exchangeStatus(request.build(), 10);
        if (status / 100 != 2) throw unavailable(status);
    }

    @Override public void deleteImage(String key) {
        int status = exchangeStatus(request("DELETE", key, Map.of()).build(), 5);
        if (status != 404 && status / 100 != 2) throw unavailable(status);
    }

    @Override public boolean contentAccess() { return true; }

    @Override public boolean holds(String key) { return head(key) >= 0; }

    @Override public byte[] readImage(String key, long sizeBytes) {
        // The range bounds what is held in memory even if the object was replaced meanwhile.
        var request = request("GET", key, Map.of("range", "bytes=0-" + (sizeBytes - 1))).timeout(Duration.ofSeconds(20));
        var response = exchange(request.build(), 20, HttpResponse.BodyHandlers.ofByteArray());
        if (response.statusCode() == 404) return null;
        if (response.statusCode() / 100 != 2) throw unavailable(response.statusCode());
        return response.body().length == sizeBytes ? response.body() : null;
    }

    private int exchangeStatus(HttpRequest request, int timeoutSeconds) {
        return exchange(request, timeoutSeconds, HttpResponse.BodyHandlers.discarding()).statusCode();
    }

    private <T> HttpResponse<T> exchange(HttpRequest request, int timeoutSeconds, HttpResponse.BodyHandler<T> body) {
        // Java 21's request timeout may end at the response headers.
        var exchange = http.sendAsync(request, body);
        try {
            return exchange.get(timeoutSeconds, TimeUnit.SECONDS);
        } catch (ExecutionException | TimeoutException e) {
            exchange.cancel(true);
            throw unavailable(-1);
        } catch (InterruptedException e) {
            exchange.cancel(true);
            Thread.currentThread().interrupt();
            throw unavailable(-1);
        }
    }

    @Override public boolean exists(String key, long sizeBytes) { return head(key) == sizeBytes; }

    @Override public boolean confirmUpload(String key, String contentType, long sizeBytes) {
        if (head(key) != sizeBytes) return false;
        byte[] head = firstBytes(key);
        return head != null && ImageSniffer.matches(contentType, head);
    }

    /** Object size or -1 when the object is absent. Storage failures are reported as 503, never as "uploaded". */
    private long head(String key) {
        try {
            HttpResponse<Void> r = http.send(request("HEAD", key, Map.of()).build(), HttpResponse.BodyHandlers.discarding());
            if (r.statusCode() == 404 || r.statusCode() == 403) return -1;
            if (r.statusCode() / 100 != 2) throw unavailable(r.statusCode());
            return r.headers().firstValueAsLong("content-length").orElse(-1);
        } catch (IOException e) {
            throw unavailable(-1);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw unavailable(-1);
        }
    }

    private byte[] firstBytes(String key) {
        try {
            HttpResponse<byte[]> r = http.send(request("GET", key, Map.of("range", "bytes=0-31")).build(), HttpResponse.BodyHandlers.ofByteArray());
            if (r.statusCode() == 404) return null;
            if (r.statusCode() / 100 != 2) throw unavailable(r.statusCode());
            return r.body().length > 32 ? java.util.Arrays.copyOf(r.body(), 32) : r.body();
        } catch (IOException e) {
            throw unavailable(-1);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw unavailable(-1);
        }
    }

    private HttpRequest.Builder request(String method, String key, Map<String, String> extra) {
        String path = path(key);
        Map<String, String> h = signer.signHeaders(method, host(), path, extra, clock.instant());
        HttpRequest.Builder b = HttpRequest.newBuilder(URI.create(endpoint.getScheme() + "://" + host() + path)).timeout(Duration.ofSeconds(5))
                .method(method, HttpRequest.BodyPublishers.noBody());
        h.forEach(b::header);
        return b;
    }

    private static ApiException unavailable(int status) {
        log.warn("object storage request failed (status {})", status); // never log URLs or keys: they carry signatures
        return new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "storage_unavailable", "Photo storage is temporarily unavailable");
    }
}
