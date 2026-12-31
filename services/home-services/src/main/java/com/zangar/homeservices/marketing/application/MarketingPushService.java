package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.notifications.domain.PushContent;
import com.zangar.homeservices.notifications.domain.PushProvider;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;
import com.zangar.homeservices.marketing.application.PushModels.Device;
import com.zangar.homeservices.marketing.application.PushModels.DispatchResult;
import com.zangar.homeservices.marketing.application.PushModels.Report;
import com.zangar.homeservices.marketing.domain.Audience;
import com.zangar.homeservices.marketing.domain.CampaignRules;
import com.zangar.homeservices.marketing.domain.PushCreative;
import com.zangar.homeservices.marketing.domain.QuietHours;
import com.zangar.homeservices.marketing.infrastructure.PushRepository;

/**
 * Sends an approved, active push campaign to its segment, in one audience: the campaign's {@code audience.recipients}
 * (CLIENT when absent). Consent, delivery preferences, the weekly cap and the devices are all that audience's. Safety rules, all enforced here on the server:
 * flag marketing.push, campaign approved and ACTIVE inside its window, recipients only with push consent, quiet hours and the
 * weekly cap respected (deferred, not dropped), at-most-once per person via mkt_push_send, texts only from the approved
 * campaign creative (never generated at send time).
 * Automation sends one person at a time through the same path ({@link #sendOne});
 * its campaigns carry audience {"automation": true} and can never be broadcast.
 * The marketing emergency stop blocks and interrupts every send. Not transactional on purpose: no database transaction spans provider I/O.
 */
@Service
public class MarketingPushService {
    static final String FLAG = "marketing.push";
    static final String CHANNEL = "zangar_marketing";
    static final ZoneId ZONE = WireTime.ZONE;
    static final int MAX_BATCH = 500;

    /** The validated content of one dispatch. */
    private record Message(Audience audience, UUID segmentId, JsonNode creative, String link) {}

    private enum Outcome { SENT, FAILED, NO_DEVICE, HANDLED, QUIET, CAPPED }

    /** What happened to one automated message; {@code retryAt} is set when it was only postponed. */
    public record Single(SingleOutcome outcome, OffsetDateTime retryAt) {}

    public enum SingleOutcome { SENT, FAILED, NO_DEVICE, NO_CONSENT, HANDLED, QUIET, CAPPED, UNAVAILABLE }

    private final PushRepository repository;
    private final MarketingFlags flags;
    private final SegmentService segments;
    private final ConsentService consents;
    private final ObjectProvider<PushProvider> provider;
    private final Clock clock;
    private final ObjectMapper mapper;
    private final SpendGate gate;

    MarketingPushService(PushRepository repository, MarketingFlags flags, SegmentService segments, ConsentService consents,
                         ObjectProvider<PushProvider> provider, Clock clock, ObjectMapper mapper,
                         SpendGate gate) {
        this.repository = repository;
        this.flags = flags;
        this.segments = segments;
        this.consents = consents;
        this.provider = provider;
        this.clock = clock;
        this.mapper = mapper;
        this.gate = gate;
    }

    boolean onReadCopy() {
        return repository.onReadCopy();
    }

    public DispatchResult dispatch(UUID campaignId, int batch) {
        flags.require(FLAG);
        if (gate.emergencyStopped()) throw new ApiException(HttpStatus.CONFLICT, "emergency_stop", "The marketing emergency stop is engaged");
        PushProvider push = provider.getIfAvailable();
        if (push == null) throw new ApiException(HttpStatus.CONFLICT, "push_provider_unavailable", "Push delivery is not enabled in this environment");
        OffsetDateTime now = OffsetDateTime.now(clock);
        Message message = sendable(campaignId, now, false);
        int limit = Math.min(Math.max(batch, 1), MAX_BATCH);
        int considered = 0, sent = 0, failed = 0, noDevice = 0, handled = 0, quiet = 0, cap = 0;
        // Recipients already handled for this campaign are excluded in SQL; deferred ones (quiet hours, cap) stay eligible next time.
        for (String subject : segments.pushAudience(message.segmentId(), MAX_BATCH * 10, campaignId)) {
            // Re-read per recipient so a stop engaged during a long batch takes effect.
            if (considered >= limit || gate.emergencyStopped()) break;
            Outcome outcome = deliver(push, campaignId, subject, message, now, false);
            switch (outcome) {
                case SENT -> { considered++; sent++; }
                case FAILED -> { considered++; failed++; }
                case NO_DEVICE -> { considered++; noDevice++; }
                case HANDLED -> handled++;
                case QUIET -> quiet++;
                case CAPPED -> cap++;
            }
        }
        return new DispatchResult(considered, sent, failed, noDevice, handled, quiet, cap);
    }

    /**
     * One message of an approved ACTIVE automation campaign to one person, with the same consent, quiet-hours, weekly-cap and
     * at-most-once rules as a broadcast. A send that no device accepted may be retried; anything else is never repeated.
     */
    public Single sendOne(UUID campaignId, String subject) {
        return sendOne(campaignId, subject, null);
    }

    /** @param expected the audience the subject belongs to, or null to take the campaign's */
    public Single sendOne(UUID campaignId, String subject, Audience expected) {
        OffsetDateTime now = OffsetDateTime.now(clock);
        PushProvider push = provider.getIfAvailable();
        Message message;
        try {
            flags.require(FLAG);
            message = sendable(campaignId, now, true);
        } catch (ApiException e) {
            return new Single(SingleOutcome.UNAVAILABLE, now.plusHours(1));
        }
        if (push == null) return new Single(SingleOutcome.UNAVAILABLE, now.plusHours(1));
        // Same stop as a broadcast; the job is only postponed, so releasing the stop sends it later.
        if (gate.emergencyStopped()) return new Single(SingleOutcome.UNAVAILABLE, now.plusHours(1));
        // The campaign may have been re-targeted since the automation was published: never send it to another audience.
        if (expected != null && message.audience() != expected) return new Single(SingleOutcome.UNAVAILABLE, now.plusHours(1));
        if (!mayReceive(message.audience(), subject)) return new Single(SingleOutcome.NO_CONSENT, null);
        return switch (deliver(push, campaignId, subject, message, now, true)) {
            case SENT -> new Single(SingleOutcome.SENT, null);
            case FAILED -> new Single(SingleOutcome.FAILED, null);
            case NO_DEVICE -> new Single(SingleOutcome.NO_DEVICE, null);
            case HANDLED -> new Single(SingleOutcome.HANDLED, null);
            case QUIET -> new Single(SingleOutcome.QUIET, quietEnd(message.audience(), subject, now));
            case CAPPED -> new Single(SingleOutcome.CAPPED, now.plusDays(1));
        };
    }

    /** Refuses a campaign an automation may not use: it must be an approved push campaign marked for automation. */
    public void requireAutomationCampaign(UUID campaignId, Audience audience) {
        var c = repository.findCampaign(campaignId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "campaign_not_found", "Campaign not found"));
        if (!"push".equals(c.channel()) || !"approved".equals(c.approval()) || !automation(mapper.readTree(c.audience()))) {
            throw invalid("The action needs an approved push campaign with audience {\"automation\": true}");
        }
        if (CampaignRules.recipients(mapper.readTree(c.audience())) != audience) {
            throw invalid("This trigger needs a campaign for the " + audience + " audience");
        }
    }

    private boolean mayReceive(Audience audience, String subject) {
        return consents.pushGranted(audience, subject) && repository.pushEnabled(audience, subject);
    }

    private OffsetDateTime quietEnd(Audience recipients, String subject, OffsetDateTime now) {
        var pref = consents.deliveryPref(recipients, subject);
        ZonedDateTime local = now.atZoneSameInstant(ZONE);
        int wait = QuietHours.minutesUntilEnd(pref.quietStartMinute(), pref.quietEndMinute(), local.getHour() * 60 + local.getMinute());
        return now.plusMinutes(Math.max(wait, 1));
    }

    private static boolean automation(JsonNode audience) {
        return audience.path("automation").asBoolean(false);
    }

    /** Refuses a campaign that may not be sent now, and returns what is to be sent. */
    private Message sendable(UUID campaignId, OffsetDateTime now, boolean forAutomation) {
        var c = repository.findCampaign(campaignId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "campaign_not_found", "Campaign not found"));
        if (!"push".equals(c.channel())) throw invalid("Campaign channel is not push");
        if (!"ACTIVE".equals(c.status()) || !"approved".equals(c.approval())) throw invalid("Campaign must be approved and ACTIVE");
        if (c.start() != null && now.isBefore(c.start())) throw invalid("Campaign has not started");
        if (c.end() != null && !now.isBefore(c.end())) throw invalid("Campaign has ended");
        JsonNode audience = mapper.readTree(c.audience());
        UUID segmentId = null;
        if (forAutomation) {
            if (!automation(audience)) throw invalid("Campaign is not marked for automation");
        } else {
            if (automation(audience)) throw invalid("An automation campaign is sent only by its automation");
            segmentId = segmentOf(audience);
            if (segments.view(segmentId).audience() != CampaignRules.recipients(audience)) {
                throw invalid("The segment belongs to another audience than the campaign's recipients");
            }
        }
        JsonNode creative = mapper.readTree(c.creative());
        PushCreative.problem(creative).ifPresent(problem -> {
            throw invalid(problem);
        });
        return new Message(CampaignRules.recipients(audience), segmentId, creative, c.link());
    }

    private static UUID segmentOf(JsonNode audience) {
        if (!audience.hasNonNull("segmentId")) throw invalid("Campaign audience needs a segmentId");
        try {
            return UUID.fromString(audience.get("segmentId").asText());
        } catch (IllegalArgumentException e) {
            throw invalid("Campaign audience segmentId is not valid");
        }
    }

    private Outcome deliver(PushProvider push, UUID campaignId, String subject, Message message, OffsetDateTime now, boolean retryFailed) {
        boolean retry = retryFailed && repository.failedExists(campaignId, subject);
        if (!retry && repository.alreadyClaimed(campaignId, subject)) return Outcome.HANDLED;
        Audience audience = message.audience();
        var pref = consents.deliveryPref(audience, subject);
        ZonedDateTime local = now.atZoneSameInstant(ZONE);
        if (QuietHours.isQuiet(pref.quietStartMinute(), pref.quietEndMinute(), local.getHour() * 60 + local.getMinute())) return Outcome.QUIET;
        long recent = repository.sentSince(audience, subject, now.minusDays(7));
        if (recent >= pref.maxPerWeek()) return Outcome.CAPPED;
        // Claim before any I/O: a unique conflict means another dispatch got there first.
        if ((retry ? repository.reclaimFailed(campaignId, subject) : repository.claim(campaignId, audience, subject)) == 0) return Outcome.HANDLED;
        // Re-check consent after the claim so a withdrawal that raced the audience query is honoured.
        List<Device> devices = mayReceive(audience, subject) ? repository.devices(audience, subject) : List.of();
        int ok = 0;
        for (Device d : devices) {
            PushContent content = new PushContent(PushCreative.text(message.creative(), "title", d.locale()).orElseThrow(),
                    PushCreative.text(message.creative(), "body", d.locale()).orElseThrow(), CHANNEL, false);
            PushProvider.Result r = push.send(d.token(), content, payload(audience, campaignId, message.link()));
            if (r == PushProvider.Result.SENT) ok++;
            if (r == PushProvider.Result.INVALID) {
                repository.deleteDevice(d.id(), d.token());
            }
        }
        String status = devices.isEmpty() ? "no_device" : ok > 0 ? "sent" : "failed";
        repository.finish(campaignId, subject, status, ok);
        return switch (status) {
            case "sent" -> Outcome.SENT;
            case "failed" -> Outcome.FAILED;
            default -> Outcome.NO_DEVICE;
        };
    }

    /** What the app routes a tap by. The apps drop a push without an event id and an action. */
    private static Map<String, String> payload(Audience audience, UUID campaignId, String link) {
        Map<String, String> data = new HashMap<>(Map.of("app", audience.app(), "eventId", "campaign:" + campaignId,
                "domain", "marketing", "action", "campaign", "campaignId", campaignId.toString()));
        Optional.ofNullable(link).ifPresent(l -> data.put("link", l));
        return data;
    }

    public Report report(UUID campaignId) {
        Map<String, Long> by = repository.countsByStatus(campaignId);
        return new Report(campaignId, by.getOrDefault("sent", 0L), by.getOrDefault("failed", 0L), by.getOrDefault("no_device", 0L), by.getOrDefault("queued", 0L));
    }

    private static ApiException invalid(String message) {
        return new ApiException(HttpStatus.CONFLICT, "invalid_state", message);
    }
}
