package com.zangar.homeservices.notifications.infrastructure;

import com.google.api.client.http.HttpTransport;
import com.google.api.client.http.LowLevelHttpRequest;
import com.google.api.client.http.LowLevelHttpResponse;
import com.google.api.client.http.javanet.NetHttpTransport;
import java.io.IOException;
import java.io.InputStream;
import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Method;

/**
 * Thin wrapper around the JDK-based transport that Firebase Admin uses by default. It changes nothing on the
 * wire (unless {@code identityEncoding} is set) and records, per thread, the HTTP status, Content-Encoding and
 * Content-Length of the last response. With that, a response the SDK cannot decode (ZipException) can be
 * classified by the real HTTP status instead of being guessed, and the next DEV run shows what FCM actually
 * returned. No headers, bodies, tokens or URLs are recorded.
 */
final class FcmHttpTransport extends HttpTransport {
    /** What the last response on this thread looked like. */
    record Observation(int status, String contentEncoding, long contentLength) { }

    private static final ThreadLocal<Observation> LAST = new ThreadLocal<>();

    private final NetHttpTransport delegate = new NetHttpTransport();
    private final Method build;
    private final boolean identityEncoding;

    /** @throws IllegalStateException when the SDK's transport no longer has the expected shape (caller falls back). */
    FcmHttpTransport(boolean identityEncoding) {
        this.identityEncoding = identityEncoding;
        try {
            Method m = NetHttpTransport.class.getDeclaredMethod("buildRequest", String.class, String.class);
            m.setAccessible(true);
            this.build = m;
        } catch (ReflectiveOperationException | RuntimeException e) {
            throw new IllegalStateException("NetHttpTransport.buildRequest is not accessible", e);
        }
    }

    static void reset() { LAST.remove(); }

    static Observation last() { return LAST.get(); }

    @Override
    public boolean supportsMethod(String method) throws IOException { return delegate.supportsMethod(method); }

    @Override
    protected LowLevelHttpRequest buildRequest(String method, String url) throws IOException {
        try {
            return new Recording((LowLevelHttpRequest) build.invoke(delegate, method, url), identityEncoding);
        } catch (InvocationTargetException e) {
            if (e.getCause() instanceof IOException io) throw io;
            throw new IOException("FCM transport failed", e.getCause());
        } catch (IllegalAccessException e) {
            throw new IOException("FCM transport failed", e);
        }
    }

    private static final class Recording extends LowLevelHttpRequest {
        private final LowLevelHttpRequest inner;
        private final boolean identityEncoding;

        Recording(LowLevelHttpRequest inner, boolean identityEncoding) {
            this.inner = inner;
            this.identityEncoding = identityEncoding;
        }

        @Override
        public void addHeader(String name, String value) throws IOException {
            if (identityEncoding && "accept-encoding".equalsIgnoreCase(name)) return; // ask for an uncompressed reply
            inner.addHeader(name, value);
        }

        @Override public void setTimeout(int connectTimeout, int readTimeout) throws IOException {
            inner.setTimeout(connectTimeout, readTimeout);
        }

        @Override public void setWriteTimeout(int writeTimeout) throws IOException { inner.setWriteTimeout(writeTimeout); }

        @Override
        public LowLevelHttpResponse execute() throws IOException {
            // The setters below are final in the base class, so the values are copied to the real request here.
            if (getStreamingContent() != null) {
                inner.setStreamingContent(getStreamingContent());
                if (getContentType() != null) inner.setContentType(getContentType());
                if (getContentEncoding() != null) inner.setContentEncoding(getContentEncoding());
                inner.setContentLength(getContentLength());
            }
            LAST.remove();
            LowLevelHttpResponse response = inner.execute();
            LAST.set(new Observation(response.getStatusCode(), response.getContentEncoding(), response.getContentLength()));
            return new Forwarding(response);
        }
    }

    private static final class Forwarding extends LowLevelHttpResponse {
        private final LowLevelHttpResponse r;

        Forwarding(LowLevelHttpResponse r) { this.r = r; }

        @Override public InputStream getContent() throws IOException { return r.getContent(); }
        @Override public String getContentEncoding() throws IOException { return r.getContentEncoding(); }
        @Override public long getContentLength() throws IOException { return r.getContentLength(); }
        @Override public String getContentType() throws IOException { return r.getContentType(); }
        @Override public String getStatusLine() throws IOException { return r.getStatusLine(); }
        @Override public int getStatusCode() throws IOException { return r.getStatusCode(); }
        @Override public String getReasonPhrase() throws IOException { return r.getReasonPhrase(); }
        @Override public int getHeaderCount() throws IOException { return r.getHeaderCount(); }
        @Override public String getHeaderName(int index) throws IOException { return r.getHeaderName(index); }
        @Override public String getHeaderValue(int index) throws IOException { return r.getHeaderValue(index); }
        @Override public void disconnect() throws IOException { r.disconnect(); }
    }
}
