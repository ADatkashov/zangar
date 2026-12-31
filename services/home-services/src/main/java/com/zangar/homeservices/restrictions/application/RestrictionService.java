package com.zangar.homeservices.restrictions.application;

import com.zangar.homeservices.operators.application.ControlAuditLog;
import com.zangar.homeservices.operators.application.OperatorDirectory;
import com.zangar.homeservices.operators.domain.OperatorPermission;
import com.zangar.homeservices.operators.domain.OperatorRole;
import com.zangar.homeservices.restrictions.application.RestrictionDtos.*;
import com.zangar.homeservices.restrictions.infrastructure.RestrictionRepository;
import com.zangar.homeservices.shared.ControlEventLog;
import com.zangar.homeservices.shared.SecurityEvents;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlQuery;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Reading restrictions and handling appeals. Restricting and lifting stay with the client block and specialist
 * restriction endpoints; an operator sees and decides only the kinds they are allowed to restrict.
 */
@Service
public class RestrictionService {
    private final RestrictionRepository repo;
    private final List<RestrictedSubjects> subjects;
    private final OperatorDirectory operators;
    private final ControlAuditLog audit;
    private final ControlEventLog events;
    private final SecurityEvents security;

    RestrictionService(RestrictionRepository repo, List<RestrictedSubjects> subjects, OperatorDirectory operators,
                       ControlAuditLog audit, ControlEventLog events, SecurityEvents security) {
        this.repo = repo;
        this.subjects = subjects;
        this.operators = operators;
        this.audit = audit;
        this.events = events;
        this.security = security;
    }

    public RestrictionPage list(Jwt actor, String subjectType, String subjectId, String state, boolean pendingAppeal,
                                int limit, int offset) {
        ControlQuery.page(limit, offset, 100);
        List<String> types = new ArrayList<>();
        OperatorRole role = role(actor);
        for (SubjectType type : SubjectType.values()) {
            if (role.allows(permission(type)) && (subjectType == null || subjectType.equals(type.code()))) types.add(type.code());
        }
        if (subjectType != null && !List.of("client", "specialist").contains(subjectType)) throw ControlQuery.invalid("Unknown subjectType");
        if (!List.of("active", "ended", "all").contains(state)) throw ControlQuery.invalid("Unknown state");
        if (types.isEmpty()) return new RestrictionPage(0, List.of());
        var filter = new RestrictionRepository.Filter(types, ControlQuery.blankToNull(subjectId), state, pendingAppeal);
        return repo.page(filter, limit, offset);
    }

    @Transactional
    public Restriction decide(Jwt actor, UUID id, AppealDecision body) {
        var found = repo.lock(id).orElseThrow(RestrictionService::notFound);
        SubjectType type = SubjectType.of(found.subjectType());
        OperatorRole role = role(actor);
        // Another kind is "not found" rather than "forbidden": the operator learns nothing about it.
        if (!role.allows(permission(type))) throw notFound();
        if (!found.active() || !"pending".equals(found.appealStatus())) {
            throw new ApiException(HttpStatus.CONFLICT, "appeal_not_pending", "There is no appeal waiting for a decision");
        }
        boolean accept = "accept".equals(body.decision());
        String reason = body.reason().strip();
        if (accept && !enforcement(type).release(found.subjectId())) {
            throw new ApiException(HttpStatus.CONFLICT, "restriction_elsewhere",
                    "The restricted specialist has moved; decide where the specialist is now");
        }
        repo.decideAppeal(id, accept ? "accepted" : "rejected", actor.getSubject(), reason);
        if (accept) {
            repo.end(type.code(), found.subjectId(), "appeal", actor.getSubject(), reason);
        }
        record(actor, role, id, type, found.subjectId(), accept);
        return repo.restriction(id);
    }

    private void record(Jwt actor, OperatorRole role, UUID id, SubjectType type, String subjectId, boolean accept) {
        String action = type.code() + (accept ? ".appeal_accepted" : ".appeal_rejected");
        if (type == SubjectType.CLIENT) {
            // The reason stays with the appeal only: the audit log cannot be erased on account deletion.
            audit.record(actor, role, action, "client", subjectId, Map.of("blocked", true),
                    Map.of("blocked", !accept, "restrictionId", id.toString()), null);
        } else {
            events.record(actor, action, UUID.fromString(subjectId));
        }
        security.record(SecurityEvents.Event.of(SecurityEvents.Type.APPEAL_DECIDED, "restriction.appeal." + (accept ? "accept" : "reject"),
                type.code(), subjectId));
    }

    public List<MyRestriction> mine(String account) {
        return repo.ofSubjects(owned(account));
    }

    @Transactional
    public MyRestriction appeal(String account, UUID id, NewAppeal body) {
        var owned = owned(account);
        var found = repo.lock(id)
                .filter(r -> r.subjectId().equals(owned.get(r.subjectType())))
                .orElseThrow(RestrictionService::notFound);
        if (!found.active()) throw new ApiException(HttpStatus.CONFLICT, "restriction_ended", "The restriction has ended");
        if (found.appealStatus() != null) {
            throw new ApiException(HttpStatus.CONFLICT, "appeal_exists", "An appeal was already filed");
        }
        repo.insertAppeal(UUID.randomUUID(), id, body.message().strip(), account);
        security.record(SecurityEvents.Event.of(SecurityEvents.Type.APPEAL_FILED, "restriction.appeal", found.subjectType(), found.subjectId()));
        return repo.ofSubjects(owned).stream().filter(r -> r.id().equals(id.toString())).findFirst().orElseThrow(RestrictionService::notFound);
    }

    /** Subject type code to the caller's own subject id. */
    private Map<String, String> owned(String account) {
        var owned = new java.util.HashMap<String, String>();
        for (RestrictedSubjects s : subjects) {
            s.ownedBy(account).ifPresent(id -> owned.put(s.type().code(), id));
        }
        return owned;
    }

    private RestrictedSubjects enforcement(SubjectType type) {
        return subjects.stream().filter(s -> s.type() == type).findFirst().orElseThrow();
    }

    private OperatorRole role(Jwt actor) {
        return operators.roleOf(actor.getSubject())
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "forbidden", "Access denied"));
    }

    private static OperatorPermission permission(SubjectType type) {
        return type == SubjectType.CLIENT ? OperatorPermission.CLIENTS_BLOCK : OperatorPermission.CATALOG_WRITE;
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "restriction_not_found", "No such restriction");
    }
}
