package com.zangar.homeservices.marketing.infrastructure.providers;

import com.zangar.homeservices.marketing.domain.providers.RecipientDirectory;
import com.zangar.homeservices.marketing.domain.providers.SpendLedger;
import java.net.URI;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.stream.Collectors;

/** SMS through Mobizon (Kazakhstan). The key travels in the query string, so the URL must never be logged. */
final class MobizonSmsProvider extends HttpMessageProvider {
    private final MessagingProperties.Sms config;

    MobizonSmsProvider(MessagingProperties.Sms config, SpendLedger ledger, RecipientDirectory recipients) {
        super("sms", "SMS (Mobizon)", Cost.of(config.priceTiyn(), config.monthlyLimitTenge()), ledger, recipients);
        this.config = config;
    }

    @Override
    Call call(String address, OutboundMessage message) {
        Map<String, String> form = new LinkedHashMap<>();
        form.put("recipient", address.replaceAll("[^0-9]", ""));
        form.put("text", message.body());
        if (config.sender() != null && !config.sender().isBlank()) form.put("from", config.sender());
        String body = form.entrySet().stream().map(e -> e.getKey() + "=" + encode(e.getValue())).collect(Collectors.joining("&"));
        URI uri = URI.create(config.baseUrl() + "/service/message/sendsmsmessage?output=json&api=v1&apiKey=" + encode(config.apiKey()));
        return new Call(uri, Map.of("Content-Type", "application/x-www-form-urlencoded"), body);
    }

    @Override
    boolean accepted(String body) {
        try {
            return JSON.readTree(body).path("code").asInt(-1) == 0;
        } catch (RuntimeException e) {
            return false;
        }
    }

    private static String encode(String value) {
        return URLEncoder.encode(value, StandardCharsets.UTF_8);
    }
}
