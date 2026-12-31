package com.zangar.homeservices.operators.application;

import com.zangar.homeservices.shared.GlobalSync;
import com.zangar.homeservices.shared.SecurityEvents;
import com.zangar.homeservices.operators.application.AdminDtos.*;
import com.zangar.homeservices.operators.domain.OperatorRole;
import com.zangar.homeservices.operators.infrastructure.OperatorRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.Map;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Administrators section (ADR-016): list, invite by subject, role change, deactivate, activate. Every write is audited. */
@Service
public class AdminService {

    private final OperatorRepository operators;
    private final OperatorDirectory directory;
    private final ControlAuditLog audit;

    private final SecurityEvents events;

    private final GlobalSync global;

    public AdminService(OperatorRepository operators, OperatorDirectory directory, ControlAuditLog audit, SecurityEvents events,
                        GlobalSync global) {
        this.global = global;
        this.events = events;
        this.operators = operators;
        this.directory = directory;
        this.audit = audit;
    }

    static final int EXPORT_MAX = 5_000;

    public record Export(List<String> header, List<List<Object>> rows, boolean truncated) {}

    /** The operator list under the same filters as CSV (ref 129). Audited; only what the list itself shows. */
    @Transactional
    public Export export(Jwt actor, String role, Boolean active, String q) {
        List<List<Object>> rows = operators.exportRows(role, active, q, EXPORT_MAX + 1);
        boolean truncated = rows.size() > EXPORT_MAX;
        audit.record(actor, callerRole(actor), "operator.exported", "operator", "all", null,
                Map.of("rows", Math.min(rows.size(), EXPORT_MAX)), null);
        return new Export(List.of("subject", "display_name", "role", "active", "invited_by", "created_at", "deactivated_at"),
                truncated ? rows.subList(0, EXPORT_MAX) : rows, truncated);
    }

    public OperatorPage list(String role, Boolean active, String q, int limit, int offset) {
        long total = operators.count(role, active, q);
        var items = operators.page(role, active, q, limit, offset);
        return new OperatorPage(total, items, directory.bootstrapSubjects().stream().sorted().toList());
    }

    @Transactional
    public OperatorView invite(Jwt actor, InviteOperator req) {
        OperatorRole role = parse(req.role());
        String subject = req.subject().strip();
        if (directory.isBootstrap(subject)) {
            throw new ApiException(HttpStatus.CONFLICT, "bootstrap_subject", "A bootstrap super admin is managed by deployment configuration");
        }
        try {
            operators.insert(subject, req.displayName().strip(), role.code(), actor.getSubject());
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "operator_exists", "This subject is already an operator; change its role or activate it");
        }
        audit.record(actor, callerRole(actor), "operator.invited", "operator", subject, null, state(role.code(), true), null);
        report(SecurityEvents.Type.OPERATOR_INVITED, "operator.invite", subject);
        return operators.load(subject);
    }

    @Transactional
    public OperatorView changeRole(Jwt actor, String subject, ChangeRole req) {
        OperatorRole role = parse(req.role());
        var current = lock(actor, subject);
        if (current.role().equals(role.code())) return current;
        if (current.active() && OperatorRole.SUPER_ADMIN.code().equals(current.role())) requireAnotherSuperAdmin(subject);
        operators.updateRole(subject, role.code());
        audit.record(actor, callerRole(actor), "operator.role_changed", "operator", subject,
                state(current.role(), current.active()), state(role.code(), current.active()), req.reason());
        report(SecurityEvents.Type.OPERATOR_ROLE_CHANGED, "operator.role_change", subject);
        return operators.load(subject);
    }

    @Transactional
    public OperatorView deactivate(Jwt actor, String subject, Reason req) {
        var current = lock(actor, subject);
        if (!current.active()) return current;
        if (OperatorRole.SUPER_ADMIN.code().equals(current.role())) requireAnotherSuperAdmin(subject);
        operators.deactivate(subject);
        audit.record(actor, callerRole(actor), "operator.deactivated", "operator", subject,
                state(current.role(), true), state(current.role(), false), reason(req));
        report(SecurityEvents.Type.OPERATOR_DEACTIVATED, "operator.deactivate", subject);
        return operators.load(subject);
    }

    @Transactional
    public OperatorView activate(Jwt actor, String subject, Reason req) {
        var current = lock(actor, subject);
        if (current.active()) return current;
        operators.activate(subject);
        audit.record(actor, callerRole(actor), "operator.activated", "operator", subject,
                state(current.role(), false), state(current.role(), true), reason(req));
        report(SecurityEvents.Type.OPERATOR_ACTIVATED, "operator.activate", subject);
        return operators.load(subject);
    }

    private void report(SecurityEvents.Type type, String action, String subject) {
        // Every change of an operator is reported here, after it was made and in its transaction.
        global.changed(GlobalSync.Record.OPERATOR, subject);
        events.record(SecurityEvents.Event.of(type, action, "operator", subject));
    }

    /** Locks the target row; refuses self-service changes and the immutable bootstrap subjects. */
    private OperatorView lock(Jwt actor, String subject) {
        if (subject.equals(actor.getSubject())) {
            throw new ApiException(HttpStatus.CONFLICT, "self_change_forbidden", "You cannot change your own access");
        }
        if (directory.isBootstrap(subject)) {
            throw new ApiException(HttpStatus.CONFLICT, "bootstrap_subject", "A bootstrap super admin is managed by deployment configuration");
        }
        return operators.lock(subject)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "operator_not_found", "No such operator"));
    }

    /** Super admins are locked in a fixed order so two concurrent demotions cannot both pass the check. */
    private void requireAnotherSuperAdmin(String except) {
        long others = operators.lockOtherSuperAdmins(except);
        if (others == 0 && directory.bootstrapSubjects().isEmpty()) {
            throw new ApiException(HttpStatus.CONFLICT, "last_super_admin", "At least one active super admin must remain");
        }
    }

    private OperatorRole callerRole(Jwt actor) {
        return directory.roleOf(actor.getSubject()).orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "forbidden", "Access denied"));
    }

    private static OperatorRole parse(String code) {
        return OperatorRole.fromCode(code).orElseThrow(() -> new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "unknown_role",
                "Role must be one of super_admin, support, finance, catalog, analyst, marketing_admin, marketing_manager, marketing_analyst"));
    }

    private static String reason(Reason r) { return r == null ? null : r.reason(); }

    private static Map<String, Object> state(String role, boolean active) { return Map.of("role", role, "active", active); }
}
