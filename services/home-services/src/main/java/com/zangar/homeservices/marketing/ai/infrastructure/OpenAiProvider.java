package com.zangar.homeservices.marketing.ai.infrastructure;

import java.net.URI;
import java.util.List;
import java.util.Map;
import tools.jackson.databind.JsonNode;

/** OpenAI Chat Completions. */
final class OpenAiProvider extends HttpAiProvider {
    OpenAiProvider(AiProviderProperties config) {
        super("openai", config, config.openai());
    }

    @Override
    Call call(Request r) {
        Object body = Map.of("model", model, "max_completion_tokens", maxOutputTokens, "messages", List.of(
                Map.of("role", "system", "content", r.system()), Map.of("role", "user", "content", r.user())));
        return new Call(URI.create(baseUrl + "/chat/completions"),
                Map.of("Authorization", "Bearer " + apiKey, "Content-Type", "application/json"), body);
    }

    @Override
    Answer read(JsonNode response) {
        JsonNode choice = response.path("choices").path(0);
        JsonNode usage = response.path("usage");
        return new Answer(choice.path("message").path("content").asString(""), usage.path("prompt_tokens").asInt(0),
                usage.path("completion_tokens").asInt(0), "stop".equals(choice.path("finish_reason").asString("")));
    }
}
