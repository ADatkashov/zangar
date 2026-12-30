package com.zangar.homeservices.marketing.infrastructure.providers;

import com.zangar.homeservices.marketing.domain.providers.RecipientDirectory;
import com.zangar.homeservices.marketing.domain.providers.SpendLedger;
import java.net.URI;
import java.util.List;
import java.util.Map;

/** WhatsApp Cloud API. A marketing message must use a template Meta has approved; the text fills its one body parameter. */
final class WhatsAppCloudProvider extends HttpMessageProvider {
    private final MessagingProperties.Whatsapp config;

    WhatsAppCloudProvider(MessagingProperties.Whatsapp config, SpendLedger ledger, RecipientDirectory recipients) {
        super("whatsapp", "WhatsApp (Cloud API)", Cost.of(config.priceTiyn(), config.monthlyLimitTenge()), ledger, recipients);
        this.config = config;
    }

    @Override
    Call call(String address, OutboundMessage message) {
        String body = JSON.writeValueAsString(Map.of("messaging_product", "whatsapp", "to", address.replaceAll("[^0-9]", ""),
                "type", "template", "template", Map.of("name", config.templateName(),
                        "language", Map.of("code", config.templateLanguage()),
                        "components", List.of(Map.of("type", "body",
                                "parameters", List.of(Map.of("type", "text", "text", message.body())))))));
        return new Call(URI.create(config.baseUrl() + "/" + config.phoneNumberId() + "/messages"),
                Map.of("Authorization", "Bearer " + config.accessToken(), "Content-Type", "application/json"), body);
    }
}
