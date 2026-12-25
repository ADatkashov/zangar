package com.zangar.homeservices.marketing.ai.domain;

import java.time.Duration;

/** One generative provider behind the gateway. Implementations must not log prompts or keys. */
public interface AiProvider {
    String id();

    Result complete(Request request) throws AiProviderException;

    /** {@code system} is trusted ZANGAR instructions; {@code user} may embed untrusted text only inside guard-wrapped blocks. */
    record Request(String purpose, String promptId, int promptVersion, String model, String system, String user,
                   int maxOutputTokens, Duration timeout) {}

    /** {@code mock} is true for adapters that do not talk to a real provider; it is carried into every stored record. */
    record Result(String text, int inputTokens, int outputTokens, String model, String provider, boolean mock) {}

    final class AiProviderException extends Exception {
        private final boolean retryable;

        public AiProviderException(String message, boolean retryable) {
            super(message);
            this.retryable = retryable;
        }

        public boolean retryable() {
            return retryable;
        }
    }
}
