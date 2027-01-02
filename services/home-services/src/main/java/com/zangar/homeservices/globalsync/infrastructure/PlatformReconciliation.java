package com.zangar.homeservices.globalsync.infrastructure;

import com.zangar.globaldata.Json;
import com.zangar.globaldata.http.ClientCredentialsToken;
import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.List;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import tools.jackson.databind.JsonNode;

/** platform-core's read-only comparison of identity records and choices with what this service holds. */
@Component
public class PlatformReconciliation {
    private static final Duration TIMEOUT = Duration.ofSeconds(30);

    public record Entry(String id, JsonNode payload) { }

    public record RecordDiff(List<String> missing, List<String> different, List<String> extra, List<String> erased) { }

    public record ChoiceDiff(List<Integer> violations, List<Integer> stricter, List<Integer> unknown,
            List<Integer> erased) { }

    private record Records(String kind, String after, boolean last, List<Entry> entries) { }

    private record Held(String kind, String subject, String scope, String name, boolean allowed) { }

    private record Choices(List<Held> choices) { }

    private final ObjectProvider<ClientCredentialsToken> token;
    private final String url;
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(TIMEOUT).build();

    PlatformReconciliation(ObjectProvider<ClientCredentialsToken> token, @Value("${zangar.global.url:}") String url) {
        this.token = token;
        this.url = url;
    }

    public RecordDiff records(String kind, String after, boolean last, List<Entry> entries)
            throws IOException, InterruptedException {
        return post("records", new Records(kind, after, last, entries), RecordDiff.class);
    }

    public ChoiceDiff choices(String kind, List<LocalRecords.Choice> held) throws IOException, InterruptedException {
        return post("choices", new Choices(held.stream()
                .map(c -> new Held(kind, c.subject(), c.scope(), c.name(), c.allowed())).toList()), ChoiceDiff.class);
    }

    private <T> T post(String path, Object body, Class<T> answer) throws IOException, InterruptedException {
        HttpRequest request = HttpRequest.newBuilder(URI.create(url).resolve("/internal/v1/identity/reconciliation/" + path))
                .timeout(TIMEOUT).header("Authorization", "Bearer " + token.getObject().get())
                .header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(Json.MAPPER.writeValueAsString(body))).build();
        HttpResponse<String> response = http.send(request, HttpResponse.BodyHandlers.ofString());
        if (response.statusCode() != 200) {
            // The status only: a body is not for logs.
            throw new IOException("platform answered " + response.statusCode());
        }
        return Json.MAPPER.readValue(response.body(), answer);
    }
}
