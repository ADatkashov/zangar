package com.zangar.homeservices.marketing.infrastructure.providers;

import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * SMS, e-mail and WhatsApp providers, from environment variables only (application.yml). {@code priceTiyn} is the price of one
 * message; {@code monthlyLimitTenge} is 0 by default, so nothing can be spent until the owner sets it.
 */
@ConfigurationProperties("zangar.integrations.messaging")
record MessagingProperties(Sms sms, Email email, Whatsapp whatsapp) {
    record Sms(boolean enabled, String apiKey, String sender, String baseUrl, long priceTiyn, long monthlyLimitTenge) {
        @Override public String toString() {
            return "Sms[enabled=" + enabled + "]";
        }
    }

    record Email(boolean enabled, String apiKey, String from, String baseUrl, long priceTiyn, long monthlyLimitTenge) {
        @Override public String toString() {
            return "Email[enabled=" + enabled + "]";
        }
    }

    record Whatsapp(boolean enabled, String accessToken, String phoneNumberId, String templateName, String templateLanguage,
                    String baseUrl, long priceTiyn, long monthlyLimitTenge) {
        @Override public String toString() {
            return "Whatsapp[enabled=" + enabled + "]";
        }
    }
}
