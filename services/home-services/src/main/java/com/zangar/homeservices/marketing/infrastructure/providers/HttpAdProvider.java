package com.zangar.homeservices.marketing.infrastructure.providers;

import com.zangar.homeservices.marketing.domain.providers.AdProvider;
import com.zangar.homeservices.marketing.domain.providers.ProviderStatus;
import com.zangar.homeservices.shared.OutboundHttp;
import java.net.URI;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/** The common part of the live advertising adapters. */
abstract class HttpAdProvider implements AdProvider {
    private static final Duration TIMEOUT = Duration.ofSeconds(20);
    static final JsonMapper JSON = JsonMapper.builder().build();

    private final OutboundHttp http = new OutboundHttp();
    private final String key;
    private final String displayName;
    private final String campaignChannel;

    HttpAdProvider(String key, String displayName, String campaignChannel) {
        this.key = key;
        this.displayName = displayName;
        this.campaignChannel = campaignChannel;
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
    public Optional<String> campaignChannel() {
        return Optional.ofNullable(campaignChannel);
    }

    @Override
    public ProviderStatus status() {
        return ProviderStatus.CONNECTED;
    }

    @Override
    public AdDraft createDraft(DraftSource source) {
        return new AdDraft("zangar-" + source.campaignId(), source);
    }

    @Override
    public List<String> validate(AdDraft draft) {
        return AdChecks.problems(draft);
    }

    @Override
    public String dryRunLaunch(AdDraft draft) {
        return "Dry run: nothing was created at " + displayName + " and no money was spent";
    }

    @Override
    public SampleReport sampleReport(AdDraft draft) {
        return AdChecks.SAMPLE;
    }

    /** {@code creating} marks a call that changes something at the network, where a lost or 5xx answer leaves the outcome unknown. */
    JsonNode call(String url, Map<String, String> headers, String body, boolean creating) throws AdCallFailed {
        OutboundHttp.Reply reply;
        try {
            reply = http.send(URI.create(url), headers, body, TIMEOUT);
        } catch (OutboundHttp.NoAnswer e) {
            throw new AdCallFailed("provider_unreachable", creating);
        }
        if (!reply.ok()) throw new AdCallFailed("provider_rejected", creating && reply.status() >= 500);
        try {
            return JSON.readTree(reply.body());
        } catch (RuntimeException e) {
            throw new AdCallFailed("provider_unreadable_answer", creating);
        }
    }

    static String json(Object value) {
        return JSON.writeValueAsString(value);
    }

    static String encode(String value) {
        return URLEncoder.encode(value, StandardCharsets.UTF_8);
    }

    static String required(JsonNode node, boolean creating) throws AdCallFailed {
        String value = node.asString("");
        if (value.isBlank()) throw new AdCallFailed("provider_unreadable_answer", creating);
        return value;
    }
}
