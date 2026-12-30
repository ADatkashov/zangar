package com.zangar.homeservices.marketing.application.providers;

import com.zangar.homeservices.marketing.application.ConsentService;
import com.zangar.homeservices.marketing.application.MarketingFlags;
import com.zangar.homeservices.marketing.application.SpendGate;
import com.zangar.homeservices.marketing.domain.QuietHours;
import com.zangar.homeservices.marketing.domain.SpendRules.Blocker;
import com.zangar.homeservices.marketing.domain.providers.MessageProvider;
import com.zangar.homeservices.marketing.domain.providers.MessageProvider.Delivery;
import com.zangar.homeservices.marketing.domain.providers.MessageProvider.DeliveryResult;
import com.zangar.homeservices.marketing.domain.providers.MessageProvider.OutboundMessage;
import com.zangar.homeservices.marketing.domain.providers.ProviderStatus;
import com.zangar.homeservices.marketing.domain.Audience;
import com.zangar.homeservices.marketing.infrastructure.PushRepository;
import com.zangar.homeservices.shared.WireTime;
import java.time.Clock;
import java.time.OffsetDateTime;
import java.time.ZonedDateTime;
import java.util.ArrayList;
import java.util.List;
import org.springframework.stereotype.Service;

/** The one entry to the message port: consent and suppression are decided here (push repeats them in its own send). */
@Service
public class MarketingMessageService {
    private static final String PUSH_FLAG = "marketing.push";
    private static final String EXTERNAL_FLAG = "marketing.external_providers";

    private final ConsentService consents;
    private final SpendGate gate;
    private final MarketingFlags flags;
    private final PushRepository pushes;
    private final Clock clock;

    MarketingMessageService(ConsentService consents, SpendGate gate, MarketingFlags flags, PushRepository pushes, Clock clock) {
        this.consents = consents;
        this.gate = gate;
        this.flags = flags;
        this.pushes = pushes;
        this.clock = clock;
    }

    /** A suppressed message never reaches the adapter. */
    public DeliveryResult send(MessageProvider provider, OutboundMessage message) {
        List<Blocker> blockers = suppression(provider.key(), message.recipient());
        if (!blockers.isEmpty()) return new DeliveryResult(Delivery.NOT_SENT, blockers.getFirst().code());
        if (external(provider) && !flags.enabled(EXTERNAL_FLAG)) {
            return new DeliveryResult(Delivery.NOT_SENT, "external_providers_disabled");
        }
        return provider.deliver(message);
    }

    /** A live adapter other than push: it leaves the service and costs money. */
    private static boolean external(MessageProvider provider) {
        return !MessageProvider.PUSH.equals(provider.key()) && provider.status() == ProviderStatus.CONNECTED;
    }

    /** Why this person may not be messaged now. No consent row means no consent; there is none for WhatsApp yet. */
    List<Blocker> suppression(String channel, String recipient) {
        List<Blocker> out = new ArrayList<>();
        if (gate.emergencyStopped()) out.add(new Blocker("emergency_stop", "The marketing emergency stop is engaged"));
        if (!consents.granted(recipient, channel)) out.add(new Blocker("no_consent", "No marketing consent for this channel"));
        var pref = consents.get(recipient);
        ZonedDateTime local = clock.instant().atZone(WireTime.ZONE);
        if (QuietHours.isQuiet(pref.quietStartMinute(), pref.quietEndMinute(), local.getHour() * 60 + local.getMinute())) {
            out.add(new Blocker("quiet_hours", "Quiet hours of the recipient"));
        }
        // The weekly cap counts what was really sent, which today is push only.
        if (pushes.sentSince(Audience.CLIENT, recipient, OffsetDateTime.now(clock).minusDays(7)) >= pref.maxPerWeek()) {
            out.add(new Blocker("weekly_cap", "Weekly message limit reached"));
        }
        return out;
    }

    /** Readiness of the channel itself. Takes no recipient: an operator must not learn one person's consent from it. */
    List<Blocker> readiness(MessageProvider provider) {
        List<Blocker> out = new ArrayList<>();
        if (gate.emergencyStopped()) out.add(new Blocker("emergency_stop", "The marketing emergency stop is engaged"));
        if (external(provider) && !flags.enabled(EXTERNAL_FLAG)) {
            out.add(new Blocker("external_providers_disabled", "External marketing providers are switched off"));
        }
        if (!MessageProvider.PUSH.equals(provider.key())) return out;
        if (!flags.enabled(PUSH_FLAG)) out.add(new Blocker("push_disabled", "Marketing push is switched off"));
        if (provider.status() != ProviderStatus.CONNECTED) {
            out.add(new Blocker("push_provider_unavailable", "Push delivery is not enabled in this environment"));
        }
        return out;
    }
}
