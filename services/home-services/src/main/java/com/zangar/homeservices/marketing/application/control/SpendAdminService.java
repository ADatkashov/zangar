package com.zangar.homeservices.marketing.application.control;

import com.zangar.homeservices.marketing.application.BudgetModels.GateStatus;
import com.zangar.homeservices.marketing.application.BudgetModels.SpendEntry;
import com.zangar.homeservices.marketing.application.BudgetModels.SpendInput;
import com.zangar.homeservices.marketing.application.CampaignModels.CampaignView;
import com.zangar.homeservices.marketing.application.CampaignService;
import com.zangar.homeservices.marketing.application.SpendGate;
import com.zangar.homeservices.marketing.domain.PaidChannels;
import com.zangar.homeservices.marketing.infrastructure.BudgetRepository;
import com.zangar.homeservices.marketing.infrastructure.SpendRepository;
import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.LocalDate;
import java.time.YearMonth;
import java.util.List;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The real spend journal and the owner's confirmation of a paid campaign's spend. Both are retry-safe. */
@Service
public class SpendAdminService {
    private static final Set<String> CONFIRMABLE = Set.of("DRAFT", "SCHEDULED", "PAUSED");

    private final SpendRepository spend;
    private final BudgetRepository budgets;
    private final CampaignService campaigns;
    private final SpendGate gate;
    private final MarketingAuditService audit;
    private final Clock clock;

    SpendAdminService(SpendRepository spend, BudgetRepository budgets, CampaignService campaigns, SpendGate gate,
                      MarketingAuditService audit, Clock clock) {
        this.spend = spend;
        this.budgets = budgets;
        this.campaigns = campaigns;
        this.gate = gate;
        this.audit = audit;
        this.clock = clock;
    }

    public List<SpendEntry> list(String month) {
        YearMonth m = month == null ? YearMonth.from(LocalDate.now(clock.withZone(WireTime.ZONE))) : BudgetAdminService.month(month);
        return spend.month(m.atDay(1));
    }

    @Transactional
    public SpendEntry record(Jwt actor, SpendInput in) {
        budgets.lockStopExclusive();
        // The key is looked up before validation: a retry must return the stored entry even if the campaign changed since.
        var existing = spend.byIdempotencyKey(in.idempotencyKey());
        if (existing.isPresent()) return replay(existing.get(), in);
        if (in.sourceNote() == null || in.sourceNote().strip().length() < 3) throw invalid("The source note needs at least 3 characters");
        SpendInput entry = in.correctsId() == null ? fresh(in) : correction(in);
        if (entry.correctsId() != null && spend.net(entry.correctsId()) + entry.amountTenge() < 0) {
            throw invalid("Corrections cannot make an entry negative");
        }
        long id = spend.insertManual(entry, actor.getSubject());
        audit.record(actor, "marketing.spend.record", id);
        return spend.find(id).orElseThrow();
    }

    /** A correction takes its dimensions from the original, and a campaign entry may leave them to be derived. */
    private static SpendEntry replay(SpendEntry stored, SpendInput in) {
        boolean same = stored.amountTenge() == in.amountTenge() && Objects.equals(stored.correctsId(), in.correctsId());
        if (same && in.correctsId() == null) {
            boolean derived = in.campaignId() != null;
            same = in.spentOn() != null && stored.spentOn().equals(in.spentOn().toString())
                    && Objects.equals(stored.campaignId(), in.campaignId())
                    && sameOrDerived(in.channel(), stored.channel(), derived)
                    && sameOrDerived(in.city(), stored.city(), derived) && sameOrDerived(in.service(), stored.service(), derived);
        }
        if (!same) throw new ApiException(HttpStatus.CONFLICT, "idempotency_conflict", "The key was used for another entry");
        return stored;
    }

    private static boolean sameOrDerived(String given, String stored, boolean derived) {
        return (derived && given == null) || Objects.equals(given, stored);
    }

    /** A correction takes its date and dimensions from the original entry, so it lands in the same budgets. */
    private SpendInput correction(SpendInput in) {
        SpendEntry original = spend.find(in.correctsId()).filter(e -> e.correctsId() == null)
                .orElseThrow(() -> invalid("Only an original entry can be corrected"));
        if (in.amountTenge() == 0) throw invalid("A correction cannot be zero");
        return new SpendInput(LocalDate.parse(original.spentOn()), in.amountTenge(), original.channel(), original.campaignId(),
                original.city(), original.service(), in.sourceNote(), in.idempotencyKey(), in.correctsId());
    }

    private SpendInput fresh(SpendInput in) {
        LocalDate today = LocalDate.now(clock.withZone(WireTime.ZONE));
        if (in.spentOn() == null || in.spentOn().isAfter(today)) throw invalid("The spend date is required and cannot be in the future");
        if (in.amountTenge() <= 0) throw invalid("A new entry needs a positive amount");
        if (in.campaignId() == null) {
            if (in.channel() == null || !PaidChannels.isPaid(in.channel())) throw invalid("Spend needs a paid channel");
            return in;
        }
        CampaignView c = campaigns.get(in.campaignId());
        if (!PaidChannels.isPaid(c.channel()) || (in.channel() != null && !in.channel().equals(c.channel()))) {
            throw invalid("The campaign does not spend on this channel");
        }
        // Every campaign entry must count against a city and a service limit.
        return new SpendInput(in.spentOn(), in.amountTenge(), c.channel(), c.id(), dimension(in.city(), c.cities(), "city"),
                dimension(in.service(), c.services(), "service"), in.sourceNote(), in.idempotencyKey(), null);
    }

    private static String dimension(String given, List<String> allowed, String name) {
        if (given == null && allowed.size() == 1) return allowed.getFirst();
        if (given == null && allowed.isEmpty()) return null;
        if (given == null || (!allowed.isEmpty() && !allowed.contains(given))) {
            throw invalid("Name the " + name + " of the campaign this spend belongs to");
        }
        return given;
    }

    public GateStatus gateStatus(UUID campaignId) {
        return gate.status(campaigns.get(campaignId));
    }

    /** Confirms the current version of the campaign. Repeating it returns the same confirmation. */
    @Transactional
    public GateStatus confirm(Jwt actor, UUID campaignId, long amountTenge, String note) {
        budgets.lockStopExclusive();
        CampaignView c = campaigns.get(campaignId);
        if (!PaidChannels.isPaid(c.channel())) throw conflict("not_paid_channel", "Only a paid campaign needs a spend confirmation");
        if (!"approved".equals(c.approvalStatus()) || !CONFIRMABLE.contains(c.status())) {
            throw conflict("invalid_state", "Only an approved campaign that is not running can be confirmed");
        }
        if (amountTenge <= 0 || amountTenge != c.budgetTotalTenge()) {
            throw conflict("amount_mismatch", "The confirmed amount must equal the campaign budget, above 0 KZT");
        }
        String hash = gate.contentHash(c);
        if (spend.confirmation(campaignId, hash).isEmpty()) {
            spend.insertConfirmation(campaignId, hash, amountTenge, note, actor.getSubject());
            budgets.journal("spend_confirmed", null, null, campaignId, null, amountTenge, note, actor.getSubject());
            audit.record(actor, "marketing.spend.confirm", campaignId);
        }
        return gate.status(c);
    }

    private static ApiException conflict(String code, String message) {
        return new ApiException(HttpStatus.CONFLICT, code, message);
    }

    private static ApiException invalid(String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_spend", message);
    }
}
