package com.zangar.homeservices.media.infrastructure;

import com.zangar.homeservices.media.domain.PhotoStorage;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Map;

/** Test-only access to package-private storage classes. */
public final class S3TestBridge {
    private S3TestBridge() {}

    public static String presign(String ak, String sk, String region, String method, String host, String path, Map<String, String> headers,
                                 int expires, Instant now) {
        return new SigV4(ak, sk, region).presignQuery(method, host, path, headers, expires, now);
    }

    public static Object create(String endpoint, String ak, String sk, Clock clock, Duration ttl) {
        return new S3PhotoStorage(endpoint, "us-east-1", "zangar-photos", ak, sk, true, ttl, clock);
    }

    public static PhotoStorage.UploadTarget prepare(Object s, String key, String type, long size) { return ((PhotoStorage) s).prepareUpload(key, type, size); }

    public static boolean confirm(Object s, String key, String type, long size) { return ((PhotoStorage) s).confirmUpload(key, type, size); }
}
