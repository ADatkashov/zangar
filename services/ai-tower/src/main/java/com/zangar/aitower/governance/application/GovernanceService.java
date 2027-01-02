package com.zangar.aitower.governance.application;

import com.zangar.aitower.governance.domain.Approval;
import com.zangar.aitower.governance.domain.Risk;
import com.zangar.aitower.governance.infrastructure.GovernanceRepository;
import com.zangar.aitower.security.Caller;
import com.zangar.aitower.security.Tokens;
import com.zangar.aitower.shared.Audit;
import com.zangar.aitower.web.ApiException;
import java.math.BigDecimal;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class GovernanceService {
    static final Duration MAX_VALIDITY = Duration.ofDays(7);

    private final GovernanceRepository repository;
    private final Audit audit;
    private final Clock clock;

    GovernanceService(GovernanceRepository repository, Audit audit, Clock clock) {
        this.repository = repository;
        this.audit = audit;
        this.clock = clock;
    }

    /** The approval is bound to the operation, the exact text of the request and who will carry it out. */
    public static String paramsHash(Risk risk, String title, String description, String assigneeId) {
        return Tokens.hash(risk.name() + '\n' + assigneeId + '\n' + title + '\n' + description);
    }

    public void request(UUID taskId, Risk risk, String paramsHash) {
        var approval = new Approval(UUID.randomUUID(), taskId, risk.name(), paramsHash, BigDecimal.ZERO, "PENDING",
                clock.instant(), null, null, null);
        repository.add(approval);
        audit.record("SYSTEM", "approval.request", approval.id(), risk.name());
    }

    /**
     * Asks again when nothing is open: an approval is single use and expires. A refusal stands until the owner assigns the
     * task again ({@code afterRefusal}).
     */
    public void ensureRequested(UUID taskId, Risk risk, String paramsHash, boolean afterRefusal) {
        if (risk != Risk.NONE && !repository.open(taskId, paramsHash, clock.instant())
                && (afterRefusal || !repository.refused(taskId, paramsHash))) {
            request(taskId, risk, paramsHash);
        }
    }

    public List<Approval> list() {
        return repository.list();
    }

    public long pending() {
        return repository.pending();
    }

    @Transactional
    public void decide(UUID id, boolean approve, BigDecimal limitUsd, Duration validFor, String note) {
        repository.get(id).orElseThrow(() -> ApiException.notFound("Approval"));
        Duration validity = validFor == null ? Duration.ofHours(24) : validFor;
        if (validity.isNegative() || validity.isZero() || validity.compareTo(MAX_VALIDITY) > 0) {
            throw ApiException.badRequest("invalid_validity", "Approvals are valid for at most 7 days");
        }
        Instant now = clock.instant();
        BigDecimal limit = limitUsd == null ? BigDecimal.ZERO : limitUsd;
        int changed = repository.decide(id, approve ? "APPROVED" : "REJECTED", limit, now, approve ? now.plus(validity) : null, note);
        if (changed == 0) {
            throw ApiException.conflict("already_decided", "The request was already decided");
        }
        audit.record(Caller.OWNER, approve ? "approval.approve" : "approval.reject", id, "limitUsd=" + limit);
    }

    /** True when a task of this risk may start now. Consumes the approval. */
    public boolean admit(UUID taskId, Risk risk, String paramsHash) {
        return risk == Risk.NONE || repository.consume(taskId, paramsHash, clock.instant());
    }

    public boolean emergencyStop() {
        return repository.emergencyStop();
    }

    @Transactional
    public void setEmergencyStop(boolean on, String reason) {
        repository.setEmergencyStop(on, reason, clock.instant());
        audit.record(Caller.OWNER, on ? "emergency_stop.on" : "emergency_stop.off", "platform", reason);
    }
}
