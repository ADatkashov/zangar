package com.zangar.homeservices.marketing.domain.providers;

import java.util.UUID;

/**
 * One marketing message channel. Callers go through the marketing message service, which applies consent and suppression;
 * the only implementations besides push are offline mocks.
 */
public interface MessageProvider {
    String PUSH = "push";

    /** The consent channel: push, email, sms or whatsapp. */
    String key();

    String displayName();

    ProviderStatus status();

    DeliveryResult deliver(OutboundMessage message);

    /** `campaignId` is used by push, whose texts come only from the approved campaign. */
    record OutboundMessage(String recipient, UUID campaignId, String title, String body) {}

    /** SIMULATED is what a mock does: the message exists nowhere outside the response. */
    enum Delivery { SIMULATED, SENT, NOT_SENT }

    record DeliveryResult(Delivery delivery, String reason) {}
}
