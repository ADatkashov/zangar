package com.zangar.homeservices.marketing.ai.infrastructure;

import com.zangar.homeservices.StubProvider;
import com.zangar.homeservices.StubProvider.Answer;
import com.zangar.homeservices.marketing.ai.domain.AiBudget;
import com.zangar.homeservices.marketing.ai.domain.AiProvider;
import com.zangar.homeservices.marketing.domain.providers.SpendLedger;
import java.time.Duration;
import java.util.concurrent.atomic.AtomicLong;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

/** The three generative adapters and their budget gate against a local stub. No real provider is ever called. */
class AiProviderContractTest {
    private final StubProvider stub = new StubProvider();
    private final AtomicLong used = new AtomicLong();
    private final SpendLedger ledger = new SpendLedger() {
        @Override public boolean reserve(String bucket, long units, long limit) {
            if (used.get() + units > limit) return false;
            used.addAndGet(units);
            return true;
        }

        @Override public void adjust(String bucket, long delta) {
            used.addAndGet(delta);
        }
    };

    @AfterEach
    void stop() {
        stub.close();
    }

    private AiProviderProperties config() {
        var vendor = new AiProviderProperties.Vendor("k-ai", stub.url());
        return new AiProviderProperties(true, "openai", "model-x", 1_000_000, 2_000_000, 100, Duration.ofSeconds(5),
                vendor, vendor, vendor);
    }

    private static final AiProvider.Request REQUEST = new AiProvider.Request("p", "id", 1, "mock-1", "system",
            "call +7 701 555 01 99 or a.person@example.kz", 800, Duration.ofSeconds(1));

    @Test void openAi() throws Exception {
        stub.answers = s -> new Answer(200, "{\"choices\":[{\"message\":{\"content\":\"```json\\n{\\\"a\\\":1}\\n```\"},"
                + "\"finish_reason\":\"stop\"}],\"usage\":{\"prompt_tokens\":10,\"completion_tokens\":5}}");
        var result = new OpenAiProvider(config()).complete(REQUEST);
        assertThat(result).isEqualTo(new AiProvider.Result("{\"a\":1}", 10, 5, "model-x", "openai", false));
        assertThat(stub.seen.getFirst().path()).isEqualTo("/chat/completions");
        assertThat(stub.seen.getFirst().header("Authorization")).isEqualTo("Bearer k-ai");
        assertThat(stub.seen.getFirst().body()).contains("\"model\":\"model-x\"", "\"max_completion_tokens\":100");
    }

    @Test void anthropicSkipsThinkingBlocks() throws Exception {
        stub.answers = s -> new Answer(200, "{\"content\":[{\"type\":\"thinking\",\"thinking\":\"\"},{\"type\":\"text\",\"text\":\"ok\"}],"
                + "\"stop_reason\":\"end_turn\",\"usage\":{\"input_tokens\":7,\"output_tokens\":3}}");
        assertThat(new AnthropicProvider(config()).complete(REQUEST).text()).isEqualTo("ok");
        assertThat(stub.seen.getFirst().path()).isEqualTo("/messages");
        assertThat(stub.seen.getFirst().header("x-api-key")).isEqualTo("k-ai");
        assertThat(stub.seen.getFirst().header("anthropic-version")).isEqualTo("2023-06-01");
    }

    @Test void geminiCountsThinkingAsOutput() throws Exception {
        stub.answers = s -> new Answer(200, "{\"candidates\":[{\"content\":{\"parts\":[{\"text\":\"ok\"}]},\"finishReason\":\"STOP\"}],"
                + "\"usageMetadata\":{\"promptTokenCount\":4,\"candidatesTokenCount\":2,\"thoughtsTokenCount\":6}}");
        assertThat(new GeminiProvider(config()).complete(REQUEST).outputTokens()).isEqualTo(8);
        assertThat(stub.seen.getFirst().path()).isEqualTo("/models/model-x:generateContent");
        assertThat(stub.seen.getFirst().header("x-goog-api-key")).isEqualTo("k-ai");
    }

    @Test void errorsAreClassified() {
        stub.answers = s -> new Answer(429, "{}");
        assertThatThrownBy(() -> new OpenAiProvider(config()).complete(REQUEST))
                .satisfies(e -> assertThat(((AiProvider.AiProviderException) e).retryable()).isTrue());
        stub.answers = s -> new Answer(401, "{}");
        assertThatThrownBy(() -> new OpenAiProvider(config()).complete(REQUEST))
                .satisfies(e -> assertThat(((AiProvider.AiProviderException) e).retryable()).isFalse());
        stub.answers = s -> new Answer(200, "{\"choices\":[{\"message\":{\"content\":\"cut\"},\"finish_reason\":\"length\"}]}");
        assertThatThrownBy(() -> new OpenAiProvider(config()).complete(REQUEST)).hasMessage("provider_incomplete_answer");
    }

    private BudgetedAiProvider budgeted(long limit) {
        return new BudgetedAiProvider(new OpenAiProvider(config()), new AiBudget.Price(1_000_000, 2_000_000), 100, ledger, () -> limit);
    }

    @Test void theBudgetGateRefusesBeforeAnyCallAndRedactsWhatIsSent() throws Exception {
        assertThatThrownBy(() -> budgeted(0).complete(REQUEST)).hasMessage("ai_budget_exhausted");
        assertThat(stub.seen).isEmpty();
        stub.answers = s -> new Answer(200, "{\"choices\":[{\"message\":{\"content\":\"ok\"},\"finish_reason\":\"stop\"}],"
                + "\"usage\":{\"prompt_tokens\":10,\"completion_tokens\":5}}");
        budgeted(1_000_000).complete(REQUEST);
        assertThat(stub.seen.getFirst().body()).contains("[phone]", "[email]").doesNotContain("555", "example.kz");
        assertThat(used.get()).isEqualTo(20);
        stub.answers = s -> new Answer(400, "{}");
        assertThatThrownBy(() -> budgeted(1_000_000).complete(REQUEST)).hasMessage("provider_http_400");
        assertThat(used.get()).isEqualTo(20);
        stub.answers = s -> new Answer(500, "{}");
        assertThatThrownBy(() -> budgeted(1_000_000).complete(REQUEST)).hasMessage("provider_http_500");
        assertThat(used.get()).isGreaterThan(200);
    }
}
