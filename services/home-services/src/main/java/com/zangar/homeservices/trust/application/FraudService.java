package com.zangar.homeservices.trust.application;

import com.zangar.homeservices.operators.application.ControlAuditLog;
import com.zangar.homeservices.operators.application.OperatorGuard;
import com.zangar.homeservices.shared.SecurityEvents;
import com.zangar.homeservices.trust.application.TrustDtos.*;
import com.zangar.homeservices.trust.domain.RuleMode;
import com.zangar.homeservices.trust.infrastructure.FraudRepository;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlPage;
import com.zangar.homeservices.web.ControlQuery;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Fraud cases and rule configuration as operators use them; every change needs a reason and is audited. */
@Service
public class FraudService {
    private static final Set<String> DECISIONS = Set.of("CONFIRMED", "FALSE_POSITIVE");

    private final FraudRepository fraud;
    private final ControlAuditLog audit;
    private final OperatorGuard guard;
    private final SecurityEvents events;

    FraudService(FraudRepository fraud, ControlAuditLog audit, OperatorGuard guard, SecurityEvents events) {
        this.fraud = fraud;
        this.audit = audit;
        this.guard = guard;
        this.events = events;
    }

    public ControlPage<CaseView> cases(String status, String rule, int limit, int offset) {
        ControlQuery.page(limit, offset, 100);
        String st = status == null || status.isBlank() ? null : status;
        if (st != null && !"OPEN".equals(st) && !DECISIONS.contains(st)) throw ControlQuery.invalid("Unknown status");
        String key = rule == null || rule.isBlank() ? null : ControlQuery.text(rule);
        return new ControlPage<>(fraud.countCases(st, key), fraud.cases(st, key, limit, offset));
    }

    public CaseDetail detail(UUID id) {
        CaseView found = fraud.findCase(id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "case_not_found", "No such fraud case"));
        return new CaseDetail(found, fraud.signals(found.ruleKey(), found.subjectId()), fraud.caseHistory(id));
    }

    @Transactional
    public CaseDetail decide(Jwt actor, UUID id, DecideCase req) {
        if (!DECISIONS.contains(req.decision())) throw ControlQuery.invalid("decision is CONFIRMED or FALSE_POSITIVE");
        detail(id);
        if (fraud.decide(id, req.decision()) == 0) {
            throw new ApiException(HttpStatus.CONFLICT, "case_decided", "The case is already decided");
        }
        String reason = req.reason().strip();
        fraud.appendCaseEvent(id, req.decision(), reason, actor.getSubject());
        audit.record(actor, guard.roleOrDeny(actor), "fraud.case_decided", "fraud_case", id.toString(),
                Map.of("status", "OPEN"), Map.of("status", req.decision()), null);
        events.record(SecurityEvents.Event.of(SecurityEvents.Type.FRAUD_CASE_DECIDED, "fraud.case_decide", "fraud_case", id));
        return detail(id);
    }

    public List<RuleView> rules() {
        return fraud.currentRules();
    }

    public List<RuleView> history(String key) {
        List<RuleView> versions = fraud.history(key);
        if (versions.isEmpty()) throw new ApiException(HttpStatus.NOT_FOUND, "rule_not_found", "No such rule");
        return versions;
    }

    @Transactional
    public RuleView change(Jwt actor, String key, ChangeRule req) {
        RuleView current = history(key).getFirst();
        validate(req);
        if (current.version() != req.version()) throw stale();
        if (RuleMode.ENFORCE.name().equals(req.mode()) && !current.enforceable()) {
            throw ControlQuery.invalid("This rule has no action it can refuse");
        }
        var next = new RuleView(key, current.version() + 1, req.mode(), req.threshold(), req.windowMinutes(),
                req.reason().strip(), actor.getSubject(), null, current.enforceable());
        try {
            fraud.insertRule(next);
        } catch (DuplicateKeyException e) {
            throw stale();
        }
        audit.record(actor, guard.roleOrDeny(actor), "risk.rule_changed", "risk_rule", key, state(current), state(next), req.reason());
        events.record(SecurityEvents.Event.of(SecurityEvents.Type.RISK_RULE_CHANGED, "risk.rule_change", "risk_rule", key));
        return history(key).getFirst();
    }

    private static void validate(ChangeRule req) {
        if (java.util.Arrays.stream(RuleMode.values()).noneMatch(m -> m.name().equals(req.mode()))) {
            throw ControlQuery.invalid("mode is DISABLED, MONITOR_ONLY, MANUAL_REVIEW or ENFORCE");
        }
        if (req.threshold() < 2 || req.threshold() > 10_000 || req.windowMinutes() < 5 || req.windowMinutes() > 43_200) {
            throw ControlQuery.invalid("threshold is 2-10000 and windowMinutes 5-43200");
        }
    }

    private static Map<String, Object> state(RuleView r) {
        return Map.of("version", r.version(), "mode", r.mode(), "threshold", r.threshold(), "windowMinutes", r.windowMinutes());
    }

    private static ApiException stale() {
        return new ApiException(HttpStatus.CONFLICT, "version_conflict", "The rule changed; reload it");
    }
}
