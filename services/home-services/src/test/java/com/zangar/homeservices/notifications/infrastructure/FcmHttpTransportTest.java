package com.zangar.homeservices.notifications.infrastructure;

import com.google.api.client.http.ByteArrayContent;
import com.google.api.client.http.GenericUrl;
import com.google.api.client.http.HttpRequest;
import com.google.api.client.http.HttpResponseException;
import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.atomic.AtomicReference;
import java.util.zip.ZipException;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** Real HTTP round trips against a local server: no FCM, no credentials, no network beyond loopback. */
class FcmHttpTransportTest {
    private HttpServer server;
    private final AtomicReference<String> seenAcceptEncoding = new AtomicReference<>();
    private final AtomicReference<String> seenBody = new AtomicReference<>();
    private final AtomicReference<String> seenContentType = new AtomicReference<>();
    private volatile int status = 200;
    private volatile boolean claimGzip = true;

    @BeforeEach
    void start() throws IOException {
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/", exchange -> {
            seenAcceptEncoding.set(exchange.getRequestHeaders().getFirst("Accept-Encoding"));
            seenContentType.set(exchange.getRequestHeaders().getFirst("Content-Type"));
            seenBody.set(new String(exchange.getRequestBody().readAllBytes(), StandardCharsets.UTF_8));
            byte[] body = "{\"name\":\"projects/p/messages/1\"}".getBytes(StandardCharsets.UTF_8); // plain JSON ...
            if (claimGzip) exchange.getResponseHeaders().add("Content-Encoding", "gzip"); // ... labelled gzip
            exchange.getResponseHeaders().add("Content-Type", "application/json");
            exchange.sendResponseHeaders(status, body.length);
            exchange.getResponseBody().write(body);
            exchange.close();
        });
        server.start();
        FcmHttpTransport.reset();
    }

    @AfterEach
    void stop() { server.stop(0); }

    private HttpRequest post(FcmHttpTransport transport) throws IOException {
        var url = new GenericUrl("http://127.0.0.1:" + server.getAddress().getPort() + "/v1/projects/p/messages:send");
        return transport.createRequestFactory().buildPostRequest(url,
                ByteArrayContent.fromString("application/json", "{\"message\":{}}"));
    }

    @Test
    void reproducesTheUndecodableGzipResponseAndRecordsTheRealStatus() throws IOException {
        var request = post(new FcmHttpTransport(false));
        var response = request.execute();
        assertThrows(ZipException.class, response::parseAsString); // same exception class as the DEV stack trace
        var seen = FcmHttpTransport.last();
        assertEquals(200, seen.status());
        assertEquals("gzip", seen.contentEncoding());
        assertEquals(FcmProvider.Result.SENT, FcmProvider.classifyUndecodableResponse(seen.status()));
    }

    @Test
    void anErrorStatusSurfacesWithItsRealStatusAndIsNeverReportedAsSent() throws IOException {
        status = 503; // observed: google-http-client swallows the gzip decode failure of an error body
        var request = post(new FcmHttpTransport(false));
        var thrown = assertThrows(HttpResponseException.class, request::execute);
        assertEquals(503, thrown.getStatusCode());
        assertEquals(503, FcmHttpTransport.last().status());
        assertEquals(FcmProvider.Result.RETRY, FcmProvider.classifyUndecodableResponse(FcmHttpTransport.last().status()));
    }

    @Test
    void requestBodyAndContentTypeReachTheServerUnchanged() throws IOException {
        claimGzip = false;
        var text = post(new FcmHttpTransport(false)).execute().parseAsString();
        assertTrue(text.contains("projects/p/messages/1"));
        assertEquals("{\"message\":{}}", seenBody.get());
        assertTrue(seenContentType.get().startsWith("application/json"));
    }

    @Test
    void defaultKeepsAcceptEncodingGzipAndIdentityModeRemovesIt() throws IOException {
        claimGzip = false;
        post(new FcmHttpTransport(false)).execute().disconnect();
        assertTrue(String.valueOf(seenAcceptEncoding.get()).contains("gzip"));
        post(new FcmHttpTransport(true)).execute().disconnect();
        assertNull(seenAcceptEncoding.get());
    }

    @Test
    void classificationNeverTreatsMissingOrErrorStatusAsAccepted() {
        assertEquals(FcmProvider.Result.RETRY, FcmProvider.classifyUndecodableResponse(null));
        assertEquals(FcmProvider.Result.SENT, FcmProvider.classifyUndecodableResponse(200));
        assertEquals(FcmProvider.Result.RETRY, FcmProvider.classifyUndecodableResponse(429));
        assertEquals(FcmProvider.Result.RETRY, FcmProvider.classifyUndecodableResponse(502));
        assertEquals(FcmProvider.Result.FAILED, FcmProvider.classifyUndecodableResponse(401));
        assertEquals(FcmProvider.Result.FAILED, FcmProvider.classifyUndecodableResponse(400));
    }
}
