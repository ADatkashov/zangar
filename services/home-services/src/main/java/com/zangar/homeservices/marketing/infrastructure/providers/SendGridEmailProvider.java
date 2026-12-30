package com.zangar.homeservices.marketing.infrastructure.providers;

import com.zangar.homeservices.marketing.domain.providers.RecipientDirectory;
import com.zangar.homeservices.marketing.domain.providers.SpendLedger;
import java.net.URI;
import java.util.List;
import java.util.Map;

/** E-mail through the SendGrid v3 API, plain text only. */
final class SendGridEmailProvider extends HttpMessageProvider {
    private final MessagingProperties.Email config;

    SendGridEmailProvider(MessagingProperties.Email config, SpendLedger ledger, RecipientDirectory recipients) {
        super("email", "Email (SendGrid)", Cost.of(config.priceTiyn(), config.monthlyLimitTenge()), ledger, recipients);
        this.config = config;
    }

    @Override
    Call call(String address, OutboundMessage message) {
        String body = JSON.writeValueAsString(Map.of(
                "personalizations", List.of(Map.of("to", List.of(Map.of("email", address)))),
                "from", Map.of("email", config.from()), "subject", message.title(),
                "content", List.of(Map.of("type", "text/plain", "value", message.body()))));
        return new Call(URI.create(config.baseUrl() + "/mail/send"),
                Map.of("Authorization", "Bearer " + config.apiKey(), "Content-Type", "application/json"), body);
    }
}
