package com.zangar.globaldata.http;

import com.zangar.globaldata.ChangeFeed;
import com.zangar.globaldata.Delivery;
import com.zangar.globaldata.Envelope;
import com.zangar.globaldata.Json;
import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.List;
import java.util.function.Supplier;
import java.util.regex.Pattern;

/** The platform API over HTTP with a service token. Redirects are not followed: the token stays with the host. */
public final class HttpPlatform implements Delivery.Transport, ChangeFeed.Source {
    private static final Pattern STREAM = Pattern.compile("[a-z][a-z0-9_-]{0,39}");
    private final URI base;
    private final Supplier<String> token;
    private final Duration timeout;
    private final HttpClient http;

    public HttpPlatform(URI base, Supplier<String> token, Duration timeout) {
        this.base = base;
        this.token = token;
        this.timeout = timeout;
        this.http = HttpClient.newBuilder().connectTimeout(timeout).build();
    }

    @Override
    public List<Delivery.Result> send(List<Envelope> events) throws IOException, InterruptedException {
        HttpRequest.Builder request = request("/internal/v1/events").header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(
                        Json.MAPPER.writeValueAsString(new Delivery.Batch(events))));
        return Json.MAPPER.readValue(call(request), Delivery.Results.class).results();
    }

    @Override
    public ChangeFeed.Page read(String stream, long after, int limit, boolean snapshot)
            throws IOException, InterruptedException {
        if (!STREAM.matcher(stream).matches()) {
            throw new IllegalArgumentException("invalid stream name");
        }
        String path = "/internal/v1/streams/" + stream + (snapshot ? "/snapshot" : "/changes") + "?after=" + after
                + "&limit=" + limit;
        return Json.MAPPER.readValue(call(request(path).GET()), ChangeFeed.Page.class);
    }

    private HttpRequest.Builder request(String path) {
        return HttpRequest.newBuilder(base.resolve(path)).timeout(timeout)
                .header("Authorization", "Bearer " + token.get());
    }

    private String call(HttpRequest.Builder request) throws IOException, InterruptedException {
        HttpResponse<String> response = http.send(request.build(), HttpResponse.BodyHandlers.ofString());
        if (response.statusCode() != 200) {
            // The status only: a body is not for logs.
            throw new IOException("platform answered " + response.statusCode());
        }
        return response.body();
    }
}
