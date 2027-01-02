package com.zangar.homeservices.marketing.ai.infrastructure;

import java.time.Duration;
import org.springframework.boot.context.properties.ConfigurationProperties;

/** The generative provider, from environment variables only (application.yml). Off unless enabled. */
@ConfigurationProperties("zangar.integrations.ai")
record AiProviderProperties(boolean enabled, String provider, String model, long inputMicroUsdPerMtok, long outputMicroUsdPerMtok,
                            int maxOutputTokens, Duration timeout, Vendor openai, Vendor anthropic, Vendor gemini) {
    record Vendor(String apiKey, String baseUrl) {
        @Override public String toString() {
            return "Vendor[baseUrl=" + baseUrl + "]";
        }
    }
}
