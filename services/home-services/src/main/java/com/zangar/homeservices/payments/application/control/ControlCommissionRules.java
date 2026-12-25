package com.zangar.homeservices.payments.application.control;

import com.zangar.homeservices.payments.domain.CommissionRule;
import com.zangar.homeservices.payments.infrastructure.CommissionRuleRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Commission rule history and the financial administrator's appends; idempotent by request id. */
@Service
public class ControlCommissionRules {
    private final CommissionRuleRepository rules;

    public ControlCommissionRules(CommissionRuleRepository rules) {
        this.rules = rules;
    }

    public List<CommissionRule.Revision> history() {
        return rules.history();
    }

    @Transactional
    public CommissionRule.Revision append(CommissionRule.Input input, Jwt jwt) {
        var roles = jwt.getClaimAsStringList("roles");
        if (roles == null || !roles.contains("finance_admin"))
            throw new AccessDeniedException("Financial administrator required");
        String actor = jwt.getSubject();
        input.requireValidScope();
        rules.lockWrites();
        var existing = rules.byRequest(input.requestId());
        if (existing.isPresent()) {
            CommissionRule.Revision r = existing.get();
            if (!actor.equals(r.actor()) || !input.equals(new CommissionRule.Input(r.requestId(), r.tier(), r.partnerId(),
                    r.categoryId(), r.city(), r.startsAt(), r.endsAt(), r.enabled(), r.bps(), r.reason())))
                throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "Request ID already used");
            return r;
        }
        return rules.append(input, actor);
    }
}
