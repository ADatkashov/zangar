package com.zangar.homeservices.marketing.ai.infrastructure;

import java.net.URI;
import java.util.List;
import java.util.Map;
import tools.jackson.databind.JsonNode;

/** Anthropic Messages API. The answer is the text blocks; thinking blocks may precede them. */
final class AnthropicProvider extends HttpAiProvider {
    private static final String API_VERSION = "2023-06-01";

    AnthropicProvider(AiProviderProperties config) {
        super("anthropic", config, config.anthropic());
    }

    @Override
    Call call(Request r) {
        Object body = Map.of("model", model, "max_tokens", maxOutputTokens, "system", r.system(),
                "messages", List.of(Map.of("role", "user", "content", r.user())));
        return new Call(URI.create(baseUrl + "/messages"),
                Map.of("x-api-key", apiKey, "anthropic-version", API_VERSION, "content-type", "application/json"), body);
    }

    @Override
    Answer read(JsonNode response) {
        StringBuilder text = new StringBuilder();
        for (JsonNode block : response.path("content")) {
            if ("text".equals(block.path("type").asString(""))) text.append(block.path("text").asString(""));
        }
        JsonNode usage = response.path("usage");
        return new Answer(text.toString(), usage.path("input_tokens").asInt(0), usage.path("output_tokens").asInt(0),
                "end_turn".equals(response.path("stop_reason").asString("")));
    }
}
