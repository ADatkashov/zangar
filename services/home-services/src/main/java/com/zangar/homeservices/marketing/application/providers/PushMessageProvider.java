package com.zangar.homeservices.marketing.application.providers;

import com.zangar.homeservices.marketing.application.MarketingPushService;
import com.zangar.homeservices.marketing.domain.providers.MessageProvider;
import com.zangar.homeservices.marketing.domain.providers.ProviderStatus;
import com.zangar.homeservices.marketing.application.MarketingPushService.SingleOutcome;
import com.zangar.homeservices.notifications.domain.PushProvider;
import java.util.Locale;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Component;

/**
 * Push on the message port. Sending is {@link MarketingPushService#sendOne}, which keeps its own consent, quiet-hours, cap,
 * at-most-once and emergency-stop rules; this class adds no second delivery path.
 */
@Component
class PushMessageProvider implements MessageProvider {
    private final MarketingPushService pushes;
    private final ObjectProvider<PushProvider> provider;

    PushMessageProvider(MarketingPushService pushes, ObjectProvider<PushProvider> provider) {
        this.pushes = pushes;
        this.provider = provider;
    }

    @Override
    public String key() {
        return PUSH;
    }

    @Override
    public String displayName() {
        return "Push (FCM)";
    }

    @Override
    public ProviderStatus status() {
        return provider.getIfAvailable() == null ? ProviderStatus.NOT_CONNECTED : ProviderStatus.CONNECTED;
    }

    /** Needs a campaign; the texts of `message` are ignored, push only sends the approved creative. */
    @Override
    public DeliveryResult deliver(OutboundMessage message) {
        if (message.campaignId() == null) return new DeliveryResult(Delivery.NOT_SENT, "campaign_required");
        SingleOutcome outcome = pushes.sendOne(message.campaignId(), message.recipient()).outcome();
        if (outcome == SingleOutcome.SENT) return new DeliveryResult(Delivery.SENT, null);
        return new DeliveryResult(Delivery.NOT_SENT, outcome.name().toLowerCase(Locale.ROOT));
    }
}
