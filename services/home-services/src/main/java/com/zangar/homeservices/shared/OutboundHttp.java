package com.zangar.homeservices.shared;

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.Map;

/**
 * One bounded call to an external provider: no redirects, no retries, and no URL, header or body in any exception or log,
 * because some providers carry their key in the query string.
 */
public final class OutboundHttp {
    private final HttpClient client = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5))
            .followRedirects(HttpClient.Redirect.NEVER).build();

    public record Reply(int status, String body) {
        public boolean ok() {
            return status >= 200 && status < 300;
        }
    }

    /** The call did not produce an answer, so it is unknown whether the provider acted on it. */
    public static final class NoAnswer extends Exception {
        private NoAnswer() {
            super("no answer from the provider");
        }
    }

    /** A null {@code body} sends a GET, anything else a POST. */
    public Reply send(URI uri, Map<String, String> headers, String body, Duration timeout) throws NoAnswer {
        HttpRequest.Builder request = HttpRequest.newBuilder(uri).timeout(timeout);
        headers.forEach(request::header);
        if (body == null) request.GET();
        else request.POST(HttpRequest.BodyPublishers.ofString(body));
        try {
            HttpResponse<String> response = client.send(request.build(), HttpResponse.BodyHandlers.ofString());
            return new Reply(response.statusCode(), response.body());
        } catch (IOException e) {
            throw new NoAnswer();
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new NoAnswer();
        }
    }
}
