package com.zangar.homeservices.marketing.infrastructure.providers;

import org.springframework.boot.context.properties.ConfigurationProperties;

/** Credentials of the advertising networks, from environment variables only (application.yml). Off unless enabled. */
@ConfigurationProperties("zangar.integrations.ads")
record AdProperties(Google google, Meta meta, TikTok tiktok, Yandex yandex) {
    record Google(boolean enabled, String clientId, String clientSecret, String refreshToken, String developerToken,
                  String customerId, String loginCustomerId, long pausedDailyBudgetMicros, String baseUrl, String tokenUrl) {
        @Override public String toString() {
            return "Google[enabled=" + enabled + "]";
        }
    }

    record Meta(boolean enabled, String accessToken, String adAccountId, String baseUrl) {
        @Override public String toString() {
            return "Meta[enabled=" + enabled + "]";
        }
    }

    record TikTok(boolean enabled, String accessToken, String advertiserId, String baseUrl) {
        @Override public String toString() {
            return "TikTok[enabled=" + enabled + "]";
        }
    }

    record Yandex(boolean enabled, String oauthToken, String clientLogin, String baseUrl) {
        @Override public String toString() {
            return "Yandex[enabled=" + enabled + "]";
        }
    }
}
