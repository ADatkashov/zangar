package com.zangar.homeservices.marketing.application.control;

import com.zangar.homeservices.marketing.application.BudgetModels.BudgetInput;
import com.zangar.homeservices.marketing.application.BudgetModels.BudgetLine;
import com.zangar.homeservices.marketing.application.BudgetModels.BudgetReport;
import com.zangar.homeservices.marketing.application.BudgetModels.JournalEntry;
import com.zangar.homeservices.marketing.application.CampaignService;
import com.zangar.homeservices.marketing.application.MarketingFlags;
import com.zangar.homeservices.marketing.domain.BudgetMath;
import com.zangar.homeservices.marketing.domain.PaidChannels;
import com.zangar.homeservices.marketing.infrastructure.BudgetRepository;
import com.zangar.homeservices.marketing.infrastructure.BudgetRepository.Key;
import com.zangar.homeservices.marketing.infrastructure.SpendRepository;
import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.LocalDate;
import java.time.YearMonth;
import java.time.format.DateTimeParseException;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeSet;
import java.util.UUID;
import java.util.stream.Stream;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Monthly budget limits and the plan-versus-actual read model with alerts and forecast. */
@Service
public class BudgetAdminService {
    private final BudgetRepository budgets;
    private final SpendRepository spend;
    private final CampaignService campaigns;
    private final MarketingFlags flags;
    private final MarketingAuditService audit;
    private final Clock clock;

    BudgetAdminService(BudgetRepository budgets, SpendRepository spend, CampaignService campaigns, MarketingFlags flags,
                       MarketingAuditService audit, Clock clock) {
        this.budgets = budgets;
        this.spend = spend;
        this.campaigns = campaigns;
        this.flags = flags;
        this.audit = audit;
        this.clock = clock;
    }

    public BudgetReport report(String monthText) {
        LocalDate today = LocalDate.now(clock.withZone(WireTime.ZONE));
        YearMonth month = monthText == null ? YearMonth.from(today) : month(monthText);
        Map<Key, Long> limits = budgets.limits(month.atDay(1));
        Map<Key, Long> actuals = spend.actuals(month.atDay(1));
        Set<Key> keys = new TreeSet<>(Comparator.comparing(Key::scope).thenComparing(Key::key));
        Stream.concat(limits.keySet().stream(), actuals.keySet().stream()).forEach(keys::add);
        keys.add(new Key("global", ""));
        List<BudgetLine> lines = keys.stream()
                .map(k -> line(k, month, today, limits.getOrDefault(k, 0L), actuals.getOrDefault(k, 0L))).toList();
        return new BudgetReport(month.toString(), "KZT", budgets.stop().engaged(), flags.enabled("marketing.ads_paid"), lines,
                lines.stream().filter(l -> l.alert() != null).toList(),
                List.of(BudgetMath.WARNING_PERCENT, BudgetMath.EXCEEDED_PERCENT), BudgetMath.FORECAST_METHOD,
                unavailable(month, today, actuals));
    }

    private static BudgetLine line(Key k, YearMonth month, LocalDate today, long limit, long actual) {
        return new BudgetLine(k.scope(), k.key(), limit, actual, Math.max(limit - actual, 0), BudgetMath.usedPercent(limit, actual),
                BudgetMath.alert(limit, actual), BudgetMath.forecast(month, today, actual));
    }

    private static String unavailable(YearMonth month, LocalDate today, Map<Key, Long> actuals) {
        if (!YearMonth.from(today).equals(month)) return "A forecast exists only for the current month";
        return actuals.getOrDefault(new Key("global", ""), 0L) > 0 ? null : "No spend is recorded this month";
    }

    public List<JournalEntry> journal() {
        return budgets.journal();
    }

    /** Setting the same amount again changes nothing and adds no journal row, so a retry is harmless. */
    @Transactional
    public BudgetReport set(Jwt actor, BudgetInput in) {
        YearMonth month = month(in.month());
        if (month.isBefore(YearMonth.from(LocalDate.now(clock.withZone(WireTime.ZONE))))) {
            throw invalid("A past month cannot be changed");
        }
        Key key = key(in.scope(), in.key() == null ? "" : in.key());
        budgets.lockStopExclusive();
        Long old = budgets.limit(key, month.atDay(1)).orElse(null);
        if (old == null || old != in.amountTenge()) {
            budgets.setLimit(key, month.atDay(1), in.amountTenge(), actor.getSubject());
            budgets.journal("budget_set", key, month.atDay(1), null, old == null ? 0L : old, in.amountTenge(), in.note(),
                    actor.getSubject());
            audit.record(actor, "marketing.budget.set", key.scope() + ":" + key.key() + ":" + month);
        }
        return report(month.toString());
    }

    private Key key(String scope, String key) {
        boolean ok = switch (scope) {
            case "global" -> key.isEmpty();
            case "channel" -> PaidChannels.isPaid(key);
            case "city", "service" -> key.matches("^[a-z][a-z-]{1,39}$");
            case "campaign" -> key.matches("[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}");
            default -> false;
        };
        if (!ok) throw invalid("The budget scope or key is not valid");
        if ("campaign".equals(scope)) campaigns.get(UUID.fromString(key));
        return new Key(scope, key);
    }

    static YearMonth month(String text) {
        try {
            return YearMonth.parse(text);
        } catch (DateTimeParseException e) {
            throw invalid("The month must be written as YYYY-MM");
        }
    }

    private static ApiException invalid(String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_budget", message);
    }
}
