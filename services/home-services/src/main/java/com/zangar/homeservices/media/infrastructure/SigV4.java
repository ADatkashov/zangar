package com.zangar.homeservices.media.infrastructure;

import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.MessageDigest;
import java.time.Instant;
import java.time.ZoneOffset;
import java.time.format.DateTimeFormatter;
import java.util.HexFormat;
import java.util.Map;
import java.util.TreeMap;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;

/** AWS Signature Version 4 for S3-compatible stores (query-string presigning and header signing). JDK only, no SDK. */
final class SigV4 {
    private static final DateTimeFormatter STAMP = DateTimeFormatter.ofPattern("yyyyMMdd'T'HHmmss'Z'").withZone(ZoneOffset.UTC);
    static final String EMPTY_SHA256 = "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855";
    static final String UNSIGNED = "UNSIGNED-PAYLOAD";

    private final String accessKey;
    private final String secretKey;
    private final String region;

    SigV4(String accessKey, String secretKey, String region) {
        this.accessKey = accessKey;
        this.secretKey = secretKey;
        this.region = region;
    }

    /** RFC 3986 encoding as required by SigV4; {@code keepSlash} for paths. */
    static String encode(String s, boolean keepSlash) {
        String e = URLEncoder.encode(s, StandardCharsets.UTF_8).replace("+", "%20").replace("*", "%2A").replace("%7E", "~");
        return keepSlash ? e.replace("%2F", "/") : e;
    }

    /** Query-string presigned URL (no scheme part: returns the query string including the signature). */
    String presignQuery(String method, String host, String path, Map<String, String> signedHeaders, int expiresSeconds, Instant now) {
        String stamp = STAMP.format(now);
        String date = stamp.substring(0, 8);
        String scope = date + "/" + region + "/s3/aws4_request";
        Map<String, String> headers = new TreeMap<>();
        headers.put("host", host);
        signedHeaders.forEach((k, v) -> headers.put(k.toLowerCase(), v.trim()));
        String signedNames = String.join(";", headers.keySet());
        Map<String, String> query = new TreeMap<>();
        query.put("X-Amz-Algorithm", "AWS4-HMAC-SHA256");
        query.put("X-Amz-Credential", accessKey + "/" + scope);
        query.put("X-Amz-Date", stamp);
        query.put("X-Amz-Expires", Integer.toString(expiresSeconds));
        query.put("X-Amz-SignedHeaders", signedNames);
        String canonicalQuery = canonicalQuery(query);
        String canonical = method + "\n" + path + "\n" + canonicalQuery + "\n" + canonicalHeaders(headers) + "\n" + signedNames + "\n" + UNSIGNED;
        String signature = sign(stamp, date, scope, canonical);
        return canonicalQuery + "&X-Amz-Signature=" + signature;
    }

    /** Authorization headers for a request with an empty body (HEAD, ranged GET). {@code extra} are signed too. */
    Map<String, String> signHeaders(String method, String host, String path, Map<String, String> extra, Instant now) {
        return signHeaders(method, host, path, extra, now, EMPTY_SHA256);
    }

    Map<String, String> signBody(String method, String host, String path, Map<String, String> extra, Instant now, byte[] body) {
        return signHeaders(method, host, path, extra, now, hex(sha256(body)));
    }

    private Map<String, String> signHeaders(String method, String host, String path, Map<String, String> extra, Instant now,
            String digest) {
        String stamp = STAMP.format(now);
        String date = stamp.substring(0, 8);
        String scope = date + "/" + region + "/s3/aws4_request";
        Map<String, String> headers = new TreeMap<>();
        headers.put("host", host);
        headers.put("x-amz-content-sha256", digest);
        headers.put("x-amz-date", stamp);
        extra.forEach((k, v) -> headers.put(k.toLowerCase(), v.trim()));
        String signedNames = String.join(";", headers.keySet());
        String canonical = method + "\n" + path + "\n\n" + canonicalHeaders(headers) + "\n" + signedNames + "\n" + digest;
        String signature = sign(stamp, date, scope, canonical);
        Map<String, String> out = new TreeMap<>(headers);
        out.remove("host"); // set by the HTTP client from the URL
        out.put("authorization", "AWS4-HMAC-SHA256 Credential=" + accessKey + "/" + scope + ", SignedHeaders=" + signedNames + ", Signature=" + signature);
        return out;
    }

    private static String canonicalQuery(Map<String, String> query) {
        StringBuilder sb = new StringBuilder();
        query.forEach((k, v) -> {
            if (sb.length() > 0) sb.append('&');
            sb.append(encode(k, false)).append('=').append(encode(v, false));
        });
        return sb.toString();
    }

    private static String canonicalHeaders(Map<String, String> headers) {
        StringBuilder sb = new StringBuilder();
        headers.forEach((k, v) -> sb.append(k).append(':').append(v).append('\n'));
        return sb.toString();
    }

    private String sign(String stamp, String date, String scope, String canonicalRequest) {
        String toSign = "AWS4-HMAC-SHA256\n" + stamp + "\n" + scope + "\n" + hex(sha256(canonicalRequest.getBytes(StandardCharsets.UTF_8)));
        byte[] k = hmac(("AWS4" + secretKey).getBytes(StandardCharsets.UTF_8), date);
        k = hmac(k, region);
        k = hmac(k, "s3");
        k = hmac(k, "aws4_request");
        return hex(hmac(k, toSign));
    }

    private static byte[] hmac(byte[] key, String data) {
        try {
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(key, "HmacSHA256"));
            return mac.doFinal(data.getBytes(StandardCharsets.UTF_8));
        } catch (GeneralSecurityException e) {
            throw new IllegalStateException(e);
        }
    }

    private static byte[] sha256(byte[] b) {
        try {
            return MessageDigest.getInstance("SHA-256").digest(b);
        } catch (GeneralSecurityException e) {
            throw new IllegalStateException(e);
        }
    }

    private static String hex(byte[] b) { return HexFormat.of().formatHex(b); }
}
