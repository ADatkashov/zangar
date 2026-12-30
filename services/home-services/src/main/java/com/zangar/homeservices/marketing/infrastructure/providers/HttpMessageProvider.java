package com.zangar.homeservices.marketing.infrastructure.providers;

import com.zangar.homeservices.marketing.domain.providers.MessageProvider;
import com.zangar.homeservices.marketing.domain.providers.ProviderStatus;
import com.zangar.homeservices.marketing.domain.providers.RecipientDirectory;
import com.zangar.homeservices.marketing.domain.providers.SpendLedger;
import com.zangar.homeservices.shared.OutboundHttp;
import java.net.URI;
import java.time.Duration;
import java.util.Map;
import tools.jackson.databind.json.JsonMapper;

/**
 * A paid message channel. The cost of one message is reserved within the monthly limit before the call; it is returned only
 * when the provider certainly refused. There is no retry, so a message is never sent twice.
 */
abstract class HttpMessageProvider implements MessageProvider {
    static final JsonMapper JSON = JsonMapper.builder().build();
    private static final Duration TIMEOUT = Duration.ofSeconds(10);

    /** What one message costs and how much may be spent in a month, both in tiyn. */
    record Cost(long priceTiyn, long monthlyLimitTiyn) {
        static Cost of(long priceTiyn, long monthlyLimitTenge) {
            return new Cost(priceTiyn, Math.multiplyExact(monthlyLimitTenge, 100));
        }
    }

    record Call(URI uri, Map<String, String> headers, String body) {}

    private final OutboundHttp http = new OutboundHttp();
    private final String key;
    private final String displayName;
    private final Cost cost;
    private final SpendLedger ledger;
    private final RecipientDirectory recipients;

    HttpMessageProvider(String key, String displayName, Cost cost, SpendLedger ledger, RecipientDirectory recipients) {
        this.key = key;
        this.displayName = displayName;
        this.cost = cost;
        this.ledger = ledger;
        this.recipients = recipients;
    }

    @Override
    public String key() {
        return key;
    }

    @Override
    public String displayName() {
        return displayName;
    }

    @Override
    public ProviderStatus status() {
        return ProviderStatus.CONNECTED;
    }

    @Override
    public DeliveryResult deliver(OutboundMessage message) {
        var address = recipients.address(message.recipient(), key);
        if (address.isEmpty()) return notSent("no_address");
        if (!ledger.reserve(key, cost.priceTiyn(), cost.monthlyLimitTiyn())) return notSent("monthly_limit");
        Call call = call(address.get(), message);
        OutboundHttp.Reply reply;
        try {
            reply = http.send(call.uri(), call.headers(), call.body(), TIMEOUT);
        } catch (OutboundHttp.NoAnswer e) {
            return notSent("provider_unreachable");
        }
        if (reply.ok() && accepted(reply.body())) return new DeliveryResult(Delivery.SENT, null);
        if (reply.status() < 500) ledger.adjust(key, -cost.priceTiyn());
        return notSent("provider_rejected");
    }

    abstract Call call(String address, OutboundMessage message);

    /** A 2xx answer may still carry a refusal. */
    boolean accepted(String body) {
        return true;
    }

    private static DeliveryResult notSent(String reason) {
        return new DeliveryResult(Delivery.NOT_SENT, reason);
    }
}
