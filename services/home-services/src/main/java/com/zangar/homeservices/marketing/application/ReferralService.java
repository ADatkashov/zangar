package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import com.zangar.homeservices.marketing.application.PromoModels.PromoInput;
import com.zangar.homeservices.marketing.application.PromoModels.PromoView;
import com.zangar.homeservices.marketing.application.ReferralModels.MyReferral;
import com.zangar.homeservices.marketing.application.ReferralModels.Program;
import com.zangar.homeservices.marketing.application.ReferralModels.ProgramInput;
import com.zangar.homeservices.marketing.application.ReferralModels.ReferralView;
import com.zangar.homeservices.marketing.domain.MarketingFeatures;
import com.zangar.homeservices.marketing.domain.PromoEligibility;
import com.zangar.homeservices.marketing.domain.PromoRejection;
import com.zangar.homeservices.marketing.domain.ReferralRules;
import com.zangar.homeservices.marketing.infrastructure.ReferralRepository;

/**
 * Referral program. Registration alone never earns anything: both rewards are created only when the referee's first completed order
 * reaches the configured minimum, once per referral, capped per referrer, and delivered as single-use personal promo codes.
 */
@Service
public class ReferralService {
    public static final String FLAG = "marketing.referrals";

    private final ReferralRepository repository;
    private final PromoService orders;
    private final PromoCodeService promoCodes;
    private final MarketingFlags flags;
    private final MarketingEventService events;

    ReferralService(ReferralRepository repository, PromoService orders, PromoCodeService promoCodes, MarketingFlags flags,
                    MarketingEventService events) {
        this.repository = repository;
        this.orders = orders;
        this.promoCodes = promoCodes;
        this.flags = flags;
        this.events = events;
    }

    public Program program() {
        return repository.program();
    }

    public Program updateProgram(String actor, ProgramInput in) {
        ReferralRules.validateProgram(in.referrerRewardTenge(), in.refereeRewardTenge(), in.minOrderTenge(),
                in.maxRewardedPerReferrer(), in.rewardValidDays());
        repository.updateProgram(in, actor);
        return program();
    }

    @Transactional
    public MyReferral mine(String subject) {
        requireProgram();
        String code = repository.codeOf(subject).orElseGet(() -> createCode(subject));
        long attached = repository.attachedCount(subject);
        long rewarded = repository.rewardedCount(subject);
        boolean has = repository.isReferee(subject);
        return new MyReferral(code, attached, rewarded, program(), has);
    }

    /** Referral rewards are ZANGAR money, so the program exists only while ZANGAR may fund discounts. */
    private void requireProgram() {
        flags.require(FLAG);
        flags.require(MarketingFeatures.PLATFORM_FUNDING);
    }

    private String createCode(String subject) {
        for (int i = 0; i < 10; i++) {
            String code = ReferralRules.randomCode(8);
            try {
                repository.insertCode(subject, code);
                return code;
            } catch (DuplicateKeyException e) {
                // either the code collided (retry) or a concurrent request created this subject's code (return it)
                var existing = repository.codeOf(subject);
                if (existing.isPresent()) return existing.get();
            }
        }
        throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "referral_code_unavailable", "Try again later");
    }

    /** Attaches the caller as referee of the code's owner. Only before the caller's first completed order, once, never to themselves. */
    @Transactional
    public void attach(String referee, String rawCode) {
        requireProgram();
        String code = rawCode == null ? "" : rawCode.trim().toUpperCase();
        String referrer = code.matches("[A-Z0-9]{8}") ? repository.ownerOf(code).orElse(null) : null;
        if (referrer == null) throw new PromoRejection("referral_not_found", "Referral code not found");
        if (referrer.equals(referee)) throw new PromoRejection("referral_self", "You cannot use your own referral code");
        long done = repository.completedOrders(referee);
        if (done > 0) throw new PromoRejection("referral_not_new", "A referral code is for new customers only");
        try {
            repository.insertReferral(referrer, referee);
        } catch (DuplicateKeyException e) {
            throw new PromoRejection("referral_already_attached", "A referral code is already applied");
        }
        events.record("referral_registered", "ref-reg:" + events.hash(referee), referee, PromoEligibility.SERVICE_ID, null, null, Map.of());
        events.record("referral_used", "ref-used:" + events.hash(referee), referee, PromoEligibility.SERVICE_ID, null, null, Map.of());
    }

    /** Idempotent: grants the rewards once for the referee's first completed order. Safe to call from a payment/completion hook or Control. */
    @Transactional
    public String qualifyOrder(UUID orderId) {
        PromoService.Order order = orders.loadOrder(orderId, false);
        if (!"completed".equals(order.status())) return "order_not_completed";
        var ref = repository.lockByReferee(order.consumer());
        if (ref.isEmpty()) return "no_referral";
        UUID refId = ref.get().id();
        String referrer = ref.get().referrer();
        if (!"ATTACHED".equals(ref.get().status())) return "already_" + ref.get().status().toLowerCase();
        if (!flags.enabled(MarketingFeatures.PLATFORM_FUNDING)) return "funding_disabled";
        Program p = program();
        if (order.amountTenge() < p.minOrderTenge()) return "order_below_minimum";
        long completed = repository.completedOrders(order.consumer());
        if (completed != 1) return "not_first_completed_order";
        long rewardedForReferrer = repository.rewardedCount(referrer);
        if (rewardedForReferrer >= p.maxRewardedPerReferrer()) return "referrer_cap_reached";
        events.record("referral_qualified", "ref-q:" + refId, order.consumer(), PromoEligibility.SERVICE_ID, null, null, Map.of());
        long total = 0;
        total += grant(refId, "referrer", referrer, p.referrerRewardTenge(), p);
        total += grant(refId, "referee", order.consumer(), p.refereeRewardTenge(), p);
        repository.markRewarded(refId, orderId);
        if (total > 0) events.record("referral_rewarded", "ref-r:" + refId, referrer, PromoEligibility.SERVICE_ID, null, null, Map.of("reward_tenge", total));
        return "rewarded";
    }

    private long grant(UUID referralId, String role, String beneficiary, long amount, Program p) {
        if (amount <= 0) return 0;
        OffsetDateTime now = OffsetDateTime.now();
        PromoView promo = promoCodes.create("system:referral", new PromoInput("RF" + ReferralRules.randomCode(10), "fixed", amount, "any", null, null,
                beneficiary, 0L, null, now.minusMinutes(1), now.plusDays(p.rewardValidDays()), 1, 1, amount, "platform", null, false, null));
        repository.insertReward(referralId, role, beneficiary, promo.id(), amount);
        return amount;
    }

    /** Fraud handling: revokes a referral and deactivates reward codes that were not used yet. Used codes are kept as history. */
    @Transactional
    public ReferralView revoke(UUID id, String reason) {
        int n = repository.revoke(id, reason);
        if (n != 1) throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The referral is unknown or already revoked");
        for (UUID promo : repository.rewardPromos(id)) {
            promoCodes.deactivate(promo, null);
        }
        return list(null).stream().filter(v -> v.id().equals(id)).findFirst().orElseThrow();
    }

    public List<ReferralView> list(String status) {
        return repository.list(status, subject -> events.hash(subject).substring(0, 12));
    }
}
