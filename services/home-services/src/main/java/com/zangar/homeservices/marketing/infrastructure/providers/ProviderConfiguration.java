package com.zangar.homeservices.marketing.infrastructure.providers;

import com.zangar.homeservices.marketing.domain.providers.AdProvider;
import com.zangar.homeservices.marketing.domain.providers.IntegrationCatalog;
import com.zangar.homeservices.marketing.domain.providers.IntegrationInfo;
import com.zangar.homeservices.marketing.domain.providers.MessageProvider;
import com.zangar.homeservices.marketing.domain.providers.RecipientDirectory;
import com.zangar.homeservices.marketing.domain.providers.SpendLedger;
import java.util.List;
import java.util.Optional;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * Chooses, per channel and network, the live adapter or the offline mock. The mock answers unless the integration is enabled
 * and every setting is present, so the service always starts.
 */
@Configuration
@EnableConfigurationProperties({MessagingProperties.class, AdProperties.class})
class ProviderConfiguration {
    private final IntegrationInfo sms;
    private final IntegrationInfo email;
    private final IntegrationInfo whatsapp;
    private final IntegrationInfo google;
    private final IntegrationInfo meta;
    private final IntegrationInfo tiktok;
    private final IntegrationInfo yandex;
    private final MessagingProperties messaging;
    private final AdProperties ads;

    ProviderConfiguration(MessagingProperties messaging, AdProperties ads) {
        this.messaging = messaging;
        this.ads = ads;
        var s = messaging.sms();
        sms = new Settings().need("ZANGAR_SMS_API_KEY", s.apiKey()).need("ZANGAR_SMS_PRICE_TIYN", s.priceTiyn())
                .info("sms", "message", s.enabled());
        var e = messaging.email();
        email = new Settings().need("ZANGAR_EMAIL_API_KEY", e.apiKey()).need("ZANGAR_EMAIL_FROM", e.from())
                .need("ZANGAR_EMAIL_PRICE_TIYN", e.priceTiyn()).info("email", "message", e.enabled());
        var w = messaging.whatsapp();
        whatsapp = new Settings().need("ZANGAR_WHATSAPP_ACCESS_TOKEN", w.accessToken())
                .need("ZANGAR_WHATSAPP_PHONE_NUMBER_ID", w.phoneNumberId()).need("ZANGAR_WHATSAPP_TEMPLATE", w.templateName())
                .need("ZANGAR_WHATSAPP_PRICE_TIYN", w.priceTiyn()).info("whatsapp", "message", w.enabled());
        var g = ads.google();
        google = new Settings().need("ZANGAR_GOOGLE_ADS_CLIENT_ID", g.clientId())
                .need("ZANGAR_GOOGLE_ADS_CLIENT_SECRET", g.clientSecret()).need("ZANGAR_GOOGLE_ADS_REFRESH_TOKEN", g.refreshToken())
                .need("ZANGAR_GOOGLE_ADS_DEVELOPER_TOKEN", g.developerToken()).need("ZANGAR_GOOGLE_ADS_CUSTOMER_ID", g.customerId())
                .need("ZANGAR_GOOGLE_ADS_PAUSED_DAILY_BUDGET_MICROS", g.pausedDailyBudgetMicros())
                .info("google_ads", "ads", g.enabled());
        var m = ads.meta();
        meta = new Settings().need("ZANGAR_META_ADS_ACCESS_TOKEN", m.accessToken())
                .need("ZANGAR_META_ADS_ACCOUNT_ID", m.adAccountId()).info("meta_ads", "ads", m.enabled());
        var t = ads.tiktok();
        tiktok = new Settings().need("ZANGAR_TIKTOK_ADS_ACCESS_TOKEN", t.accessToken())
                .need("ZANGAR_TIKTOK_ADS_ADVERTISER_ID", t.advertiserId()).info("tiktok_ads", "ads", t.enabled());
        var y = ads.yandex();
        yandex = new Settings().need("ZANGAR_YANDEX_ADS_OAUTH_TOKEN", y.oauthToken()).info("yandex_ads", "ads", y.enabled());
    }

    @Bean
    IntegrationCatalog marketingIntegrations() {
        return () -> List.of(sms, email, whatsapp, google, meta, tiktok, yandex);
    }

    /** The service keeps no consumer phone numbers or e-mail addresses, so a live channel reaches nobody until it does. */
    @Bean
    RecipientDirectory recipientDirectory() {
        return (subject, channel) -> Optional.empty();
    }

    @Bean
    AdProvider googleAdsProvider() {
        return google.live() ? new GoogleAdsProvider(ads.google()) : new MockAdProvider("google_ads", "Google Ads", "google_ads");
    }

    @Bean
    AdProvider metaAdsProvider() {
        return meta.live() ? new MetaAdsProvider(ads.meta()) : new MockAdProvider("meta_ads", "Meta Ads", "meta_ads");
    }

    @Bean
    AdProvider tiktokAdsProvider() {
        return tiktok.live() ? new TikTokAdsProvider(ads.tiktok()) : new MockAdProvider("tiktok_ads", "TikTok Ads", "tiktok_ads");
    }

    /** Campaigns have no yandex_ads channel yet (needs a migration), so its launch is always blocked. */
    @Bean
    AdProvider yandexAdsProvider() {
        return yandex.live() ? new YandexAdsProvider(ads.yandex()) : new MockAdProvider("yandex_ads", "Yandex Direct", null);
    }

    @Bean
    MessageProvider emailMessageProvider(SpendLedger ledger, RecipientDirectory recipients) {
        return email.live() ? new SendGridEmailProvider(messaging.email(), ledger, recipients) : new MockMessageProvider("email", "Email");
    }

    @Bean
    MessageProvider smsMessageProvider(SpendLedger ledger, RecipientDirectory recipients) {
        return sms.live() ? new MobizonSmsProvider(messaging.sms(), ledger, recipients) : new MockMessageProvider("sms", "SMS");
    }

    @Bean
    MessageProvider whatsappMessageProvider(SpendLedger ledger, RecipientDirectory recipients) {
        return whatsapp.live() ? new WhatsAppCloudProvider(messaging.whatsapp(), ledger, recipients)
                : new MockMessageProvider("whatsapp", "WhatsApp");
    }
}
