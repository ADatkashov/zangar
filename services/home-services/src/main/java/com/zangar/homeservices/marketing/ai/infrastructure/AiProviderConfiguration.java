package com.zangar.homeservices.marketing.ai.infrastructure;

import com.zangar.homeservices.marketing.ai.domain.AiBudget;
import com.zangar.homeservices.marketing.ai.domain.AiPricing;
import com.zangar.homeservices.marketing.ai.domain.AiProvider;
import com.zangar.homeservices.marketing.domain.providers.IntegrationCatalog;
import com.zangar.homeservices.marketing.domain.providers.IntegrationInfo;
import com.zangar.homeservices.marketing.domain.providers.SpendLedger;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.function.Function;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * Picks the generative provider of this environment: the selected live adapter behind the budget gate when it is enabled and
 * fully configured, otherwise the offline mock. There is never a silent fallback from a live provider to the mock.
 */
@Configuration
@EnableConfigurationProperties(AiProviderProperties.class)
class AiProviderConfiguration {
    private static final Logger LOG = LoggerFactory.getLogger(AiProviderConfiguration.class);

    private record Vendor(AiProviderProperties.Vendor config, String keyVariable, Function<AiProviderProperties, AiProvider> adapter) {}

    private final AiProviderProperties config;
    private final Map<String, Vendor> vendors = new LinkedHashMap<>();

    AiProviderConfiguration(AiProviderProperties config) {
        this.config = config;
        vendors.put("openai", new Vendor(config.openai(), "ZANGAR_OPENAI_API_KEY", OpenAiProvider::new));
        vendors.put("anthropic", new Vendor(config.anthropic(), "ZANGAR_ANTHROPIC_API_KEY", AnthropicProvider::new));
        vendors.put("gemini", new Vendor(config.gemini(), "ZANGAR_GEMINI_API_KEY", GeminiProvider::new));
    }

    @Bean
    AiProvider marketingAiProvider(SpendLedger ledger, AiAssistantRepository settings) {
        for (IntegrationInfo info : infos()) {
            if (info.enabled() && !info.missingSettings().isEmpty()) {
                LOG.warn("integration {} is enabled but not configured; missing {}", info.key(), info.missingSettings());
            }
            if (info.live()) {
                return new BudgetedAiProvider(vendors.get(info.key()).adapter().apply(config), price(), config.maxOutputTokens(),
                        ledger, () -> settings.settings().monthlyLimitMicroUsd());
            }
        }
        return new MockAiProvider();
    }

    @Bean
    AiPricing aiPricing(AiProvider marketingAiProvider) {
        Map<String, AiBudget.Price> prices = new LinkedHashMap<>();
        prices.put("mock-1", new AiBudget.Price(0, 0));
        if (marketingAiProvider instanceof BudgetedAiProvider) prices.put(config.model(), price());
        return () -> prices;
    }

    @Bean
    IntegrationCatalog aiIntegrations() {
        return this::infos;
    }

    private AiBudget.Price price() {
        return new AiBudget.Price(config.inputMicroUsdPerMtok(), config.outputMicroUsdPerMtok());
    }

    private List<IntegrationInfo> infos() {
        return vendors.entrySet().stream().map(e -> info(e.getKey(), e.getValue())).toList();
    }

    private IntegrationInfo info(String key, Vendor vendor) {
        List<String> missing = new ArrayList<>();
        if (blank(vendor.config().apiKey())) missing.add(vendor.keyVariable());
        if (blank(config.model())) missing.add("ZANGAR_AI_MODEL");
        if (config.inputMicroUsdPerMtok() <= 0) missing.add("ZANGAR_AI_INPUT_MICRO_USD_PER_MTOK");
        if (config.outputMicroUsdPerMtok() <= 0) missing.add("ZANGAR_AI_OUTPUT_MICRO_USD_PER_MTOK");
        return new IntegrationInfo(key, "ai", config.enabled() && key.equals(config.provider()), List.copyOf(missing));
    }

    private static boolean blank(String value) {
        return value == null || value.isBlank();
    }
}
