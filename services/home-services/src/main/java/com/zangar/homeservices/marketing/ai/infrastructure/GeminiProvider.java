package com.zangar.homeservices.marketing.ai.infrastructure;

import java.net.URI;
import java.util.List;
import java.util.Map;
import tools.jackson.databind.JsonNode;

/** Google Gemini generateContent. Thinking tokens are billed as output and counted so. */
final class GeminiProvider extends HttpAiProvider {
    GeminiProvider(AiProviderProperties config) {
        super("gemini", config, config.gemini());
    }

    @Override
    Call call(Request r) {
        Object body = Map.of("systemInstruction", Map.of("parts", List.of(Map.of("text", r.system()))),
                "contents", List.of(Map.of("role", "user", "parts", List.of(Map.of("text", r.user())))),
                "generationConfig", Map.of("maxOutputTokens", maxOutputTokens));
        return new Call(URI.create(baseUrl + "/models/" + model + ":generateContent"),
                Map.of("x-goog-api-key", apiKey, "Content-Type", "application/json"), body);
    }

    @Override
    Answer read(JsonNode response) {
        JsonNode candidate = response.path("candidates").path(0);
        StringBuilder text = new StringBuilder();
        for (JsonNode part : candidate.path("content").path("parts")) {
            if (!part.path("thought").asBoolean(false)) text.append(part.path("text").asString(""));
        }
        JsonNode usage = response.path("usageMetadata");
        return new Answer(text.toString(), usage.path("promptTokenCount").asInt(0),
                usage.path("candidatesTokenCount").asInt(0) + usage.path("thoughtsTokenCount").asInt(0),
                "STOP".equals(candidate.path("finishReason").asString("")));
    }
}
