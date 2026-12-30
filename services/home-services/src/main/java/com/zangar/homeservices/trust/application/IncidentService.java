package com.zangar.homeservices.trust.application;

import com.zangar.homeservices.operators.application.ControlAuditLog;
import com.zangar.homeservices.operators.application.OperatorDirectory;
import com.zangar.homeservices.operators.application.OperatorGuard;
import com.zangar.homeservices.operators.domain.OperatorPermission;
import com.zangar.homeservices.shared.SecurityEvents;
import com.zangar.homeservices.trust.application.TrustDtos.*;
import com.zangar.homeservices.trust.domain.IncidentStatus;
import com.zangar.homeservices.trust.infrastructure.IncidentRepository;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlPage;
import com.zangar.homeservices.web.ControlQuery;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Security incidents. Every change needs a reason, is appended to the timeline and written to the Control audit; the
 * version sent by the client rejects a change based on stale data. A closed incident never changes.
 */
@Service
public class IncidentService {
    private static final Set<String> CATEGORIES = Set.of("ACCESS", "ACCOUNT", "FRAUD", "DATA", "AVAILABILITY", "OTHER");
    private static final Set<String> SEVERITIES = Set.of("P0", "P1", "P2", "P3");

    private final IncidentRepository incidents;
    private final ControlAuditLog audit;
    private final OperatorGuard guard;
    private final OperatorDirectory operators;
    private final SecurityEvents events;

    IncidentService(IncidentRepository incidents, ControlAuditLog audit, OperatorGuard guard, OperatorDirectory operators,
                    SecurityEvents events) {
        this.incidents = incidents;
        this.audit = audit;
        this.guard = guard;
        this.operators = operators;
        this.events = events;
    }

    private record Change(String kind, String action, String from, String to, String reason) {}

    public ControlPage<IncidentView> list(String status, String severity, String category, int limit, int offset) {
        ControlQuery.page(limit, offset, 100);
        String st = status == null || status.isBlank() ? null : status(status).name();
        String sv = severity == null || severity.isBlank() ? null : known(SEVERITIES, severity, "severity");
        String ct = category == null || category.isBlank() ? null : known(CATEGORIES, category, "category");
        return new ControlPage<>(incidents.count(st, sv, ct), incidents.page(st, sv, ct, limit, offset));
    }

    public IncidentDetail detail(UUID id) {
        return new IncidentDetail(load(id), incidents.timeline(id));
    }

    @Transactional
    public IncidentDetail create(Jwt actor, CreateIncident req) {
        String category = known(CATEGORIES, req.category(), "category");
        String severity = known(SEVERITIES, req.severity(), "severity");
        if (req.cityId() != null && !incidents.cityExists(req.cityId())) throw ControlQuery.invalid("Unknown cityId");
        UUID id = UUID.randomUUID();
        incidents.insert(id, req.title().strip(), category, severity, req.cityId(), actor.getSubject());
        incidents.append(id, "CREATED", null, IncidentStatus.OPEN.name(), req.reason().strip(), actor.getSubject());
        audit.record(actor, guard.roleOrDeny(actor), "incident.created", "incident", id.toString(), null,
                Map.of("category", category, "severity", severity), req.reason());
        events.record(SecurityEvents.Event.of(SecurityEvents.Type.INCIDENT_CREATED, "incident.create", "incident", id)
                .inCityOf(req.cityId()));
        return detail(id);
    }

    @Transactional
    public IncidentDetail assign(Jwt actor, UUID id, AssignIncident req) {
        var current = changeable(id);
        String assignee = ControlQuery.blankToNull(req.assignee());
        if (assignee != null && operators.roleOf(assignee).filter(r -> r.allows(OperatorPermission.SECURITY_MANAGE)).isEmpty()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_assignee", "The assignee must be an active security operator");
        }
        return save(actor, with(current, current.severity(), current.status(), assignee), req.version(),
                new Change("ASSIGNED", "incident.assigned", current.assignee(), assignee, req.reason()));
    }

    @Transactional
    public IncidentDetail changeSeverity(Jwt actor, UUID id, ChangeSeverity req) {
        var current = changeable(id);
        String severity = known(SEVERITIES, req.severity(), "severity");
        return save(actor, with(current, severity, current.status(), current.assignee()), req.version(),
                new Change("SEVERITY_CHANGED", "incident.severity_changed", current.severity(), severity, req.reason()));
    }

    @Transactional
    public IncidentDetail changeStatus(Jwt actor, UUID id, ChangeStatus req) {
        var current = changeable(id);
        IncidentStatus next = status(req.status());
        if (!status(current.status()).canBecome(next)) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_transition", "The incident cannot move to this status");
        }
        return save(actor, with(current, current.severity(), next.name(), current.assignee()), req.version(),
                new Change("STATUS_CHANGED", "incident.status_changed", current.status(), next.name(), req.reason()));
    }

    private IncidentDetail save(Jwt actor, IncidentView next, int version, Change change) {
        if (incidents.update(next, version) == 0) {
            throw new ApiException(HttpStatus.CONFLICT, "version_conflict", "The incident changed; reload it");
        }
        String reason = change.reason().strip();
        incidents.append(next.id(), change.kind(), change.from(), change.to(), reason, actor.getSubject());
        audit.record(actor, guard.roleOrDeny(actor), change.action(), "incident", next.id().toString(),
                value(change.from()), value(change.to()), reason);
        events.record(SecurityEvents.Event.of(SecurityEvents.Type.INCIDENT_CHANGED, change.action(), "incident", next.id())
                .inCityOf(next.cityId()));
        return detail(next.id());
    }

    private static Map<String, String> value(String v) {
        return Map.of("value", v == null ? "" : v);
    }

    private static IncidentView with(IncidentView i, String severity, String status, String assignee) {
        return new IncidentView(i.id(), i.title(), i.category(), severity, status, assignee, i.cityId(), i.version(),
                i.createdBy(), i.createdAt(), i.updatedAt());
    }

    private IncidentView load(UUID id) {
        return incidents.find(id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "incident_not_found", "No such incident"));
    }

    private IncidentView changeable(UUID id) {
        var current = load(id);
        if (IncidentStatus.CLOSED.name().equals(current.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "incident_closed", "A closed incident cannot change");
        }
        return current;
    }

    private static IncidentStatus status(String value) {
        try {
            return IncidentStatus.valueOf(value);
        } catch (IllegalArgumentException e) {
            throw ControlQuery.invalid("Unknown status");
        }
    }

    private static String known(Set<String> allowed, String value, String field) {
        if (!allowed.contains(value)) throw ControlQuery.invalid("Unknown " + field);
        return value;
    }
}
