package com.zangar.homeservices.marketing.infrastructure.providers;

import com.zangar.homeservices.marketing.domain.providers.AdProvider;
import com.zangar.homeservices.marketing.domain.providers.MessageProvider;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/** Every advertising network and every non-push message channel is a mock. */
@Configuration
class MockProviderConfiguration {
    @Bean
    AdProvider googleAdsProvider() {
        return new MockAdProvider("google_ads", "Google Ads", "google_ads");
    }

    @Bean
    AdProvider metaAdsProvider() {
        return new MockAdProvider("meta_ads", "Meta Ads", "meta_ads");
    }

    @Bean
    AdProvider tiktokAdsProvider() {
        return new MockAdProvider("tiktok_ads", "TikTok Ads", "tiktok_ads");
    }

    /** Campaigns have no yandex_ads channel yet (needs a migration), so its launch is always blocked. */
    @Bean
    AdProvider yandexAdsProvider() {
        return new MockAdProvider("yandex_ads", "Yandex Direct", null);
    }

    @Bean
    MessageProvider emailMessageProvider() {
        return new MockMessageProvider("email", "Email");
    }

    @Bean
    MessageProvider smsMessageProvider() {
        return new MockMessageProvider("sms", "SMS");
    }

    @Bean
    MessageProvider whatsappMessageProvider() {
        return new MockMessageProvider("whatsapp", "WhatsApp");
    }
}
