package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.marketing.application.BudgetModels.Confirmation;
import com.zangar.homeservices.marketing.application.BudgetModels.GateStatus;
import com.zangar.homeservices.marketing.application.CampaignModels.CampaignView;
import com.zangar.homeservices.marketing.domain.PaidChannels;
import com.zangar.homeservices.marketing.domain.SpendRules;
import com.zangar.homeservices.marketing.domain.SpendRules.Blocker;
import com.zangar.homeservices.marketing.domain.SpendRules.Line;
import com.zangar.homeservices.marketing.infrastructure.BudgetRepository;
import com.zangar.homeservices.marketing.infrastructure.SpendRepository;
import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.web.ApiException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Clock;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/**
 * The only place that decides whether a campaign may start spending. {@link CampaignService#act} calls it for every launch and
 * resume, so Control actions, the scheduler and AI approval execution cannot go around it.
 */
@Component
public class SpendGate {
    private static final String ADS_PAID = "marketing.ads_paid";

    private final BudgetRepository budgets;
    private final SpendRepository spend;
    private final MarketingFlags flags;
    private final Clock clock;
    private final MarketingMetrics metrics;

    SpendGate(BudgetRepository budgets, SpendRepository spend, MarketingFlags flags, Clock clock,
              MarketingMetrics metrics) {
        this.budgets = budgets;
        this.spend = spend;
        this.flags = flags;
        this.clock = clock;
        this.metrics = metrics;
    }

    /** Holds budget changes and the emergency stop back until the caller's launch transaction ends. Take before any campaign lock. */
    void lockForLaunch() {
        budgets.lockStopShared();
    }

    public boolean emergencyStopped() {
        return budgets.stop().engaged();
    }

    void requireLaunchAllowed(CampaignView c) {
        List<Blocker> blockers = blockers(c);
        if (!blockers.isEmpty()) {
            metrics.spendGateRefused(blockers.getFirst().code());
            throw new ApiException(HttpStatus.CONFLICT, blockers.getFirst().code(), blockers.getFirst().message());
        }
    }

    public GateStatus status(CampaignView c) {
        List<Blocker> blockers = blockers(c);
        boolean paid = PaidChannels.isPaid(c.channel());
        return new GateStatus(c.id(), paid, blockers.isEmpty(), blockers, confirmation(c).orElse(null));
    }

    /** Identifies the confirmed version of a campaign: every content field and the number of its last edit. */
    public String contentHash(CampaignView c) {
        String content = String.join("\u001f", c.channel(), String.valueOf(c.budgetTotalTenge()), String.valueOf(c.budgetDailyTenge()),
                String.valueOf(c.startsAt()), String.valueOf(c.endsAt()), String.join(",", c.cities()), String.join(",", c.services()),
                String.valueOf(c.audience()), String.valueOf(c.creative()), String.valueOf(c.landingDeepLink()), c.fundingSource(),
                String.valueOf(c.partnerId()), String.valueOf(spend.lastEdit(c.id())));
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(content.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

    private Optional<Confirmation> confirmation(CampaignView c) {
        return spend.confirmation(c.id(), contentHash(c));
    }

    private List<Blocker> blockers(CampaignView c) {
        List<Blocker> out = new ArrayList<>();
        if (emergencyStopped()) out.add(new Blocker("emergency_stop", "The marketing emergency stop is engaged"));
        if (!PaidChannels.isPaid(c.channel())) return out;
        out.addAll(SpendRules.blockers(new SpendRules.Facts(flags.enabled(ADS_PAID), c.budgetTotalTenge(), spend.campaignTotal(c.id()),
                !c.cities().isEmpty(), confirmation(c).isPresent(), limits(c))));
        return out;
    }

    /** Every monthly limit that applies to the campaign in the current month. */
    private List<Line> limits(CampaignView c) {
        LocalDate month = LocalDate.now(clock.withZone(WireTime.ZONE)).withDayOfMonth(1);
        Map<BudgetRepository.Key, Long> limit = budgets.limits(month);
        Map<BudgetRepository.Key, Long> actual = spend.actuals(month);
        List<BudgetRepository.Key> keys = new ArrayList<>();
        keys.add(new BudgetRepository.Key("global", ""));
        keys.add(new BudgetRepository.Key("channel", c.channel()));
        c.cities().forEach(city -> keys.add(new BudgetRepository.Key("city", city)));
        c.services().forEach(service -> keys.add(new BudgetRepository.Key("service", service)));
        keys.add(new BudgetRepository.Key("campaign", c.id().toString()));
        return keys.stream().map(k -> new Line(k.scope(), k.key(), limit.getOrDefault(k, 0L), actual.getOrDefault(k, 0L))).toList();
    }
}
