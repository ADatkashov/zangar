package com.zangar.homeservices.marketing.application.control;

import java.util.UUID;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import com.zangar.homeservices.marketing.application.ReferralModels.Program;
import com.zangar.homeservices.marketing.application.ReferralModels.ProgramInput;
import com.zangar.homeservices.marketing.application.ReferralModels.ReferralView;
import com.zangar.homeservices.marketing.application.ReferralService;

/** Audited referral program changes, manual qualification and revocation made by Control. */
@Service
public class ReferralAdminService {
    private final ReferralService referrals;
    private final MarketingAuditService audit;

    ReferralAdminService(ReferralService referrals, MarketingAuditService audit) {
        this.referrals = referrals;
        this.audit = audit;
    }

    @Transactional
    public Program updateProgram(Jwt actor, ProgramInput in) {
        Program p = referrals.updateProgram(actor.getSubject(), in);
        audit.record(actor, "marketing.referral.program", in.referrerRewardTenge() + "/" + in.refereeRewardTenge());
        return p;
    }

    @Transactional
    public String qualify(Jwt actor, UUID orderId) {
        String result = referrals.qualifyOrder(orderId);
        audit.record(actor, "marketing.referral.qualify", orderId + ":" + result);
        return result;
    }

    @Transactional
    public ReferralView revoke(Jwt actor, UUID id, String reason) {
        ReferralView v = referrals.revoke(id, reason);
        audit.record(actor, "marketing.referral.revoke", id);
        return v;
    }
}
