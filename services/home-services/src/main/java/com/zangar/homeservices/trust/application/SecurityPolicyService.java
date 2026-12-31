package com.zangar.homeservices.trust.application;

import com.zangar.homeservices.operators.application.ControlAuditLog;
import com.zangar.homeservices.operators.application.OperatorGuard;
import com.zangar.homeservices.shared.SecurityEvents;
import com.zangar.homeservices.trust.application.PolicyDtos.*;
import com.zangar.homeservices.trust.domain.PolicyKey;
import com.zangar.homeservices.trust.infrastructure.SecurityPolicyRepository;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlQuery;
import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Drafting and approving policy versions. One operator writes, another approves; the author may only withdraw
 * (reject) their own draft. Going back to an earlier text is a new version that is approved like any other.
 */
@Service
public class SecurityPolicyService {
    private static final Set<String> DECISIONS = Set.of("APPROVED", "REJECTED");

    private final SecurityPolicyRepository policies;
    private final ControlAuditLog audit;
    private final OperatorGuard guard;
    private final SecurityEvents events;

    SecurityPolicyService(SecurityPolicyRepository policies, ControlAuditLog audit, OperatorGuard guard,
                          SecurityEvents events) {
        this.policies = policies;
        this.audit = audit;
        this.guard = guard;
        this.events = events;
    }

    /** Every policy, written or not. */
    public List<PolicySummary> summaries() {
        return Arrays.stream(PolicyKey.values()).map(k -> summary(k.wire(), policies.versions(k.wire()))).toList();
    }

    public PolicyDetail detail(String key) {
        require(key);
        return new PolicyDetail(key, policies.versions(key));
    }

    @Transactional
    public PolicyDetail draft(Jwt actor, String key, DraftPolicy req) {
        List<PolicyVersion> versions = detail(key).versions();
        int latest = versions.isEmpty() ? 0 : versions.getFirst().version();
        if (req.basedOn() != latest) throw stale();
        if (!versions.isEmpty() && "PENDING".equals(versions.getFirst().status())) {
            throw new ApiException(HttpStatus.CONFLICT, "draft_pending", "Decide the pending version first");
        }
        String title = req.title();
        String body = req.body();
        if (req.restoredFrom() != null) {
            PolicyVersion source = find(versions, req.restoredFrom());
            if (!"APPROVED".equals(source.status())) throw ControlQuery.invalid("Only an approved version can be restored");
            title = source.title();
            body = source.body();
        }
        if (title == null || title.isBlank() || body == null || body.isBlank()) {
            throw ControlQuery.invalid("title and body are required");
        }
        var next = new PolicyVersion(key, latest + 1, title.strip(), body.strip(), req.reason().strip(),
                req.restoredFrom(), actor.getSubject(), null, "PENDING", null, null, null, false);
        try {
            policies.insertVersion(next);
        } catch (DuplicateKeyException e) {
            throw stale();
        }
        record(actor, "security.policy_drafted", key, state(next.version(), "PENDING"), req.reason());
        return detail(key);
    }

    @Transactional
    public PolicyDetail decide(Jwt actor, String key, int version, DecidePolicy req) {
        if (!DECISIONS.contains(req.decision())) throw ControlQuery.invalid("decision is APPROVED or REJECTED");
        PolicyVersion current = find(detail(key).versions(), version);
        if (!"PENDING".equals(current.status())) throw decided();
        if ("APPROVED".equals(req.decision()) && current.author().equals(actor.getSubject())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "second_operator_required",
                    "Another operator has to approve this version");
        }
        try {
            policies.insertDecision(key, version, req.decision(), req.reason().strip(), actor.getSubject());
        } catch (DuplicateKeyException e) {
            throw decided();
        }
        record(actor, "security.policy_decided", key, state(version, req.decision()), req.reason());
        return detail(key);
    }

    private void record(Jwt actor, String action, String key, Map<String, Object> after, String reason) {
        audit.record(actor, guard.roleOrDeny(actor), action, "security_policy", key, null, after, reason);
        events.record(SecurityEvents.Event.of(SecurityEvents.Type.SECURITY_POLICY_CHANGED, action,
                "security_policy", key));
    }

    private static PolicySummary summary(String key, List<PolicyVersion> versions) {
        var inForce = versions.stream().filter(PolicyVersion::inForce).findFirst().orElse(null);
        var pending = versions.stream().filter(v -> "PENDING".equals(v.status())).findFirst().orElse(null);
        return new PolicySummary(key, versions.isEmpty() ? 0 : versions.getFirst().version(),
                inForce == null ? null : inForce.version(), inForce == null ? null : inForce.title(),
                pending == null ? null : pending.version());
    }

    private static Map<String, Object> state(int version, String status) {
        var state = new LinkedHashMap<String, Object>();
        state.put("version", version);
        state.put("status", status);
        return state;
    }

    private static PolicyVersion find(List<PolicyVersion> versions, int version) {
        return versions.stream().filter(v -> v.version() == version).findFirst()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "policy_version_not_found", "No such version"));
    }

    private static void require(String key) {
        if (Arrays.stream(PolicyKey.values()).noneMatch(k -> k.wire().equals(key))) {
            throw new ApiException(HttpStatus.NOT_FOUND, "policy_not_found", "No such policy");
        }
    }

    private static ApiException stale() {
        return new ApiException(HttpStatus.CONFLICT, "version_conflict", "The policy changed; reload it");
    }

    private static ApiException decided() {
        return new ApiException(HttpStatus.CONFLICT, "version_decided", "This version is already decided");
    }
}
