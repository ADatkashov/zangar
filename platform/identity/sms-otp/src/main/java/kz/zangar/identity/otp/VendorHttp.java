package kz.zangar.identity.otp;

import java.io.IOException;
import java.net.ConnectException;
import java.net.http.HttpClient;
import java.net.http.HttpConnectTimeoutException;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Minimal HTTP plumbing shared by the real vendor providers. JDK {@link HttpClient} only (no new dependency in the
 * 512 MB Keycloak image). Errors are mapped to {@link SmsProvider.SmsException} with FIXED messages: a vendor body or
 * a request payload can echo the number or the code, so neither is ever copied into an exception, a log or a metric.
 * Retryable means "certainly not accepted": only a refused/timed-out CONNECT, before any request bytes were sent.
 * Any HTTP response (even 5xx) is ambiguous — the vendor may have accepted and charged the message — so it is fatal.
 */
final class VendorHttp {
    private VendorHttp() {}

    record Result(int status, String body) {}

    @FunctionalInterface
    interface Transport {
        Result post(String url, String contentType, String body, Map<String, String> headers) throws IOException, InterruptedException;
    }

    /** One shared client: {@link HttpClient} is thread-safe, and providers are constructed per request by the SPI. */
    private static final HttpClient CLIENT = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(3)).build();

    /** Production transport. The outer {@link ResilientSmsProvider} timeout (5 s default) stays the hard bound. */
    static Transport jdk() {
        HttpClient client = CLIENT;
        return (url, contentType, body, headers) -> {
            var b = HttpRequest.newBuilder(java.net.URI.create(url))
                    .timeout(Duration.ofSeconds(4))
                    .header("Content-Type", contentType)
                    .POST(HttpRequest.BodyPublishers.ofString(body, StandardCharsets.UTF_8));
            headers.forEach(b::header);
            HttpResponse<String> r = client.send(b.build(), HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
            return new Result(r.statusCode(), r.body() == null ? "" : r.body());
        };
    }

    static SmsProvider.SmsException failure(String what, IOException e) {
        boolean retryable = e instanceof ConnectException || e instanceof HttpConnectTimeoutException;
        return new SmsProvider.SmsException(what, null, retryable);
    }

    static SmsProvider.SmsException failure(String what) {
        return new SmsProvider.SmsException(what, null);
    }

    private static final Pattern SIX_DIGITS = Pattern.compile("(?<![0-9])([0-9]{6})(?![0-9])");

    /** The one OTP code inside a {@link SmsProvider#send} text (see {@link OtpMessages}). Never logged by callers. */
    static String extractCode(String text) {
        if (text == null) return null;
        Matcher m = SIX_DIGITS.matcher(text);
        return m.find() ? m.group(1) : null;
    }

    static String jsonField(String body, String name) {
        if (body == null) return null;
        Matcher m = Pattern.compile("\"" + Pattern.quote(name) + "\"\\s*:\\s*\"?([A-Za-z0-9._-]+)\"?").matcher(body);
        return m.find() ? m.group(1) : null;
    }

    static String jsonEscape(String v) {
        StringBuilder sb = new StringBuilder(v.length() + 8);
        for (int i = 0; i < v.length(); i++) {
            char c = v.charAt(i);
            switch (c) {
                case '"' -> sb.append("\\\"");
                case '\\' -> sb.append("\\\\");
                case '\n' -> sb.append("\\n");
                case '\r' -> sb.append("\\r");
                case '\t' -> sb.append("\\t");
                default -> {
                    if (c < 0x20) sb.append(String.format("\\u%04x", (int) c));
                    else sb.append(c);
                }
            }
        }
        return sb.toString();
    }

    static String form(String name, String value) {
        return URLEncoder.encode(name, StandardCharsets.UTF_8) + "=" + URLEncoder.encode(value, StandardCharsets.UTF_8);
    }
}
