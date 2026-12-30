package com.zangar.homeservices.marketing.ai.infrastructure;

import com.zangar.homeservices.marketing.ai.domain.AiProvider;
import com.zangar.homeservices.shared.OutboundHttp;
import java.net.URI;
import java.time.Duration;
import java.util.Map;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/**
 * The common part of the live generative adapters. The configured model, output limit and timeout replace the caller's, which
 * were chosen for the mock. Nothing of the prompt, the answer or the key is logged.
 */
abstract class HttpAiProvider implements AiProvider {
    static final JsonMapper JSON = JsonMapper.builder().build();

    record Call(URI uri, Map<String, String> headers, Object body) {}

    /** {@code complete} is false when the model stopped for any reason but a finished answer. */
    record Answer(String text, int inputTokens, int outputTokens, boolean complete) {}

    private final OutboundHttp http = new OutboundHttp();
    private final String id;
    final String model;
    final int maxOutputTokens;
    final String apiKey;
    final String baseUrl;
    private final Duration timeout;

    HttpAiProvider(String id, AiProviderProperties config, AiProviderProperties.Vendor vendor) {
        this.id = id;
        this.model = config.model();
        this.maxOutputTokens = config.maxOutputTokens();
        this.timeout = config.timeout();
        this.apiKey = vendor.apiKey();
        this.baseUrl = vendor.baseUrl();
    }

    @Override
    public String id() {
        return id;
    }

    @Override
    public Result complete(Request request) throws AiProviderException {
        Call call = call(request);
        OutboundHttp.Reply reply;
        try {
            reply = http.send(call.uri(), call.headers(), JSON.writeValueAsString(call.body()), timeout);
        } catch (OutboundHttp.NoAnswer e) {
            throw new AiProviderException("provider_unreachable", true);
        }
        if (!reply.ok()) {
            // Only a plain 4xx certainly cost nothing; see BudgetedAiProvider.
            throw new AiProviderException("provider_http_" + reply.status(), reply.status() == 429 || reply.status() >= 500);
        }
        Answer answer;
        try {
            answer = read(JSON.readTree(reply.body()));
        } catch (RuntimeException e) {
            throw new AiProviderException("provider_unreadable_answer", false);
        }
        if (!answer.complete() || answer.text().isBlank()) throw new AiProviderException("provider_incomplete_answer", false);
        return new Result(unfenced(answer.text()), answer.inputTokens(), answer.outputTokens(), model, id, false);
    }

    abstract Call call(Request request);

    abstract Answer read(JsonNode response);

    /** Models often wrap requested JSON in a Markdown fence. */
    private static String unfenced(String text) {
        String t = text.strip();
        if (!t.startsWith("```") || !t.endsWith("```") || t.indexOf('\n') < 0) return t;
        return t.substring(t.indexOf('\n') + 1, t.length() - 3).strip();
    }
}
