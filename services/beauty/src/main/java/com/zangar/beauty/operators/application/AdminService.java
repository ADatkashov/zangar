package com.zangar.beauty.operators.application;

import com.zangar.beauty.operators.domain.OperatorPage;
import com.zangar.beauty.operators.domain.OperatorRole;
import com.zangar.beauty.operators.domain.OperatorView;
import com.zangar.beauty.operators.infrastructure.OperatorRepository;
import com.zangar.beauty.shared.GlobalEvents;
import com.zangar.beauty.web.ApiException;
import com.zangar.beauty.web.PageQuery;
import java.util.Arrays;
import java.util.Map;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Operator assignments, managed by super admins inside this service only (never a Keycloak admin call). */
@Service
public class AdminService {
    private static final String TARGET = "operator";

    private final OperatorRepository operators;
    private final OperatorDirectory directory;
    private final ControlAuditLog audit;
    private final ObjectProvider<GlobalEvents> global;

    AdminService(OperatorRepository operators, OperatorDirectory directory, ControlAuditLog audit,
                 ObjectProvider<GlobalEvents> global) {
        this.global = global;
        this.operators = operators;
        this.directory = directory;
        this.audit = audit;
    }

    @Transactional(readOnly = true)
    public OperatorPage list(PageQuery page) {
        var result = page.result(operators.count(), operators.page(page.size(), page.offset()));
        return new OperatorPage(result.total(), result.items(), result.hasNext(),
                directory.bootstrapSubjects().stream().sorted().toList());
    }

    @Transactional
    public OperatorView invite(Jwt actor, String subject, String displayName, String role) {
        OperatorRole parsed = parse(role);
        if (directory.isBootstrap(subject)) throw bootstrapSubject();
        if (!operators.insert(subject, displayName.strip(), parsed.code(), actor.getSubject())) {
            throw new ApiException(HttpStatus.CONFLICT, "operator_exists", "The operator already exists");
        }
        audit.record(actor, "operator.invited", TARGET, subject, null, state(parsed.code(), true), null);
        report(subject);
        return load(subject);
    }

    @Transactional
    public OperatorView changeRole(Jwt actor, String subject, String role, String reason) {
        OperatorRole parsed = parse(role);
        OperatorView current = lock(actor, subject);
        if (current.role().equals(parsed.code())) return current;
        if (isSuperAdmin(current)) requireAnotherSuperAdmin(subject);
        operators.updateRole(subject, parsed.code());
        audit.record(actor, "operator.role_changed", TARGET, subject, state(current.role(), current.active()),
                state(parsed.code(), current.active()), reason);
        report(subject);
        return load(subject);
    }

    /** Idempotent: repeating the current state changes nothing and writes no audit row. */
    @Transactional
    public OperatorView setActive(Jwt actor, String subject, boolean active, String reason) {
        OperatorView current = lock(actor, subject);
        if (current.active() == active) return current;
        if (!active && isSuperAdmin(current)) requireAnotherSuperAdmin(subject);
        operators.setActive(subject, active);
        audit.record(actor, active ? "operator.activated" : "operator.deactivated", TARGET, subject,
                state(current.role(), current.active()), state(current.role(), active), reason);
        report(subject);
        return load(subject);
    }

    private void report(String subject) {
        global.ifAvailable(events -> events.operatorChanged(subject));
    }

    /** Locks the target row; refuses self-service changes and the immutable bootstrap subjects. */
    private OperatorView lock(Jwt actor, String subject) {
        if (subject.equals(actor.getSubject())) {
            throw new ApiException(HttpStatus.CONFLICT, "self_change_forbidden", "You cannot change your own access");
        }
        if (directory.isBootstrap(subject)) throw bootstrapSubject();
        return operators.lock(subject).orElseThrow(AdminService::notFound);
    }

    private void requireAnotherSuperAdmin(String except) {
        if (operators.lockOthers(OperatorRole.SUPER_ADMIN.code(), except) == 0 && directory.bootstrapSubjects().isEmpty()) {
            throw new ApiException(HttpStatus.CONFLICT, "last_super_admin", "At least one active super admin must remain");
        }
    }

    private static boolean isSuperAdmin(OperatorView operator) {
        return operator.active() && OperatorRole.SUPER_ADMIN.code().equals(operator.role());
    }

    private OperatorView load(String subject) {
        return operators.find(subject).orElseThrow(AdminService::notFound);
    }

    private static OperatorRole parse(String code) {
        return OperatorRole.fromCode(code).orElseThrow(() -> new ApiException(HttpStatus.UNPROCESSABLE_ENTITY,
                "unknown_role", "Unknown operator role; expected one of "
                        + Arrays.stream(OperatorRole.values()).map(OperatorRole::code).toList()));
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "operator_not_found", "No such operator");
    }

    private static ApiException bootstrapSubject() {
        return new ApiException(HttpStatus.CONFLICT, "bootstrap_subject",
                "A bootstrap super admin is managed by deployment configuration");
    }

    private static Map<String, Object> state(String role, boolean active) {
        return Map.of("role", role, "active", active);
    }
}
