package com.zangar.homeservices.marketing.application.providers;

import com.zangar.homeservices.marketing.application.MarketingMetrics;
import com.zangar.homeservices.marketing.application.control.MarketingAuditService;
import com.zangar.homeservices.marketing.application.providers.ProviderModels.DryRun;
import com.zangar.homeservices.marketing.application.providers.ProviderModels.DryRunInput;
import com.zangar.homeservices.marketing.application.providers.ProviderModels.IntegrationView;
import com.zangar.homeservices.marketing.application.providers.ProviderModels.MessageDryRun;
import com.zangar.homeservices.marketing.application.providers.ProviderModels.ProviderView;
import com.zangar.homeservices.marketing.domain.SpendRules.Blocker;
import com.zangar.homeservices.marketing.domain.providers.AdProvider;
import com.zangar.homeservices.marketing.domain.providers.IntegrationCatalog;
import com.zangar.homeservices.marketing.domain.providers.MessageProvider;
import com.zangar.homeservices.marketing.domain.providers.ProviderStatus;
import com.zangar.homeservices.web.ApiException;
import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import java.util.stream.Stream;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;

/** The provider list and dry runs of ZANGAR Control. */
@Service
public class MarketingProviderService {
    private final List<AdProvider> ads;
    private final List<MessageProvider> messages;
    private final AdDryRunService adDryRuns;
    private final MarketingMessageService messageRules;
    private final MarketingAuditService audit;
    private final MarketingMetrics metrics;
    private final List<IntegrationCatalog> catalogs;

    MarketingProviderService(List<AdProvider> ads, List<MessageProvider> messages, AdDryRunService adDryRuns,
                             MarketingMessageService messageRules, MarketingAuditService audit,
                             MarketingMetrics metrics, List<IntegrationCatalog> catalogs) {
        this.catalogs = catalogs;
        this.ads = ads;
        this.messages = messages;
        this.adDryRuns = adDryRuns;
        this.messageRules = messageRules;
        this.audit = audit;
        this.metrics = metrics;
    }

    public List<ProviderView> list() {
        Stream<ProviderView> adViews = ads.stream().map(p -> view(p.key(), "ads", p.displayName(), p.status()));
        Stream<ProviderView> messageViews = messages.stream().map(p -> view(p.key(), "message", p.displayName(), p.status()));
        return Stream.concat(adViews, messageViews).sorted(Comparator.comparing(ProviderView::kind).thenComparing(ProviderView::key)).toList();
    }

    /** Every external integration, including AI, with what it still needs. */
    public List<IntegrationView> integrations() {
        return catalogs.stream().flatMap(c -> c.integrations().stream())
                .map(i -> new IntegrationView(i.key(), i.kind(), i.configuration(), i.enabled(), i.missingSettings()))
                .sorted(Comparator.comparing(IntegrationView::kind).thenComparing(IntegrationView::key)).toList();
    }

    /** Nothing is sent or spent. */
    public DryRun dryRun(Jwt actor, String key, DryRunInput input) {
        DryRun result = ads.stream().filter(p -> p.key().equals(key)).findFirst()
                .map(p -> adResult(p, input))
                .orElseGet(() -> messageResult(message(key)));
        audit.record(actor, "marketing.provider.dry_run", key);
        return result;
    }

    private DryRun adResult(AdProvider provider, DryRunInput input) {
        if (input.campaignId() == null) throw required("campaignId");
        return new DryRun(provider.key(), true, provider.status() == ProviderStatus.MOCK,
                adDryRuns.dryRun(provider, input.campaignId()), null);
    }

    private DryRun messageResult(MessageProvider provider) {
        List<Blocker> blockers = messageRules.readiness(provider);
        metrics.messageDryRun(provider.key(), blockers.isEmpty());
        return new DryRun(provider.key(), true, provider.status() == ProviderStatus.MOCK, null,
                new MessageDryRun(blockers.isEmpty(), blockers));
    }

    private MessageProvider message(String key) {
        return messages.stream().filter(p -> p.key().equals(key)).findFirst()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "provider_not_found", "Unknown provider"));
    }

    private static ProviderView view(String key, String kind, String name, ProviderStatus status) {
        return new ProviderView(key, kind, name, status.name().toLowerCase(Locale.ROOT));
    }

    private static ApiException required(String field) {
        return new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", field + " is required for this provider");
    }
}
