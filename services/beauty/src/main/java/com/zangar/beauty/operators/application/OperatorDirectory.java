package com.zangar.beauty.operators.application;

import com.zangar.beauty.operators.domain.OperatorMe;
import com.zangar.beauty.operators.domain.OperatorPermission;
import com.zangar.beauty.operators.domain.OperatorRole;
import com.zangar.beauty.operators.infrastructure.OperatorRepository;
import java.util.Arrays;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.stream.Collectors;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

/**
 * Resolves the operator role of a Keycloak subject on every request (no cache), so deactivation and role changes apply
 * immediately. Bootstrap subjects (deployment configuration, never data) are always super_admin.
 */
@Component
public class OperatorDirectory {
    private final OperatorRepository operators;
    private final Set<String> bootstrap;

    OperatorDirectory(OperatorRepository operators, @Value("${zangar.control.bootstrap-super-admins:}") List<String> bootstrap) {
        this.operators = operators;
        this.bootstrap = bootstrap.stream().map(String::strip).filter(s -> !s.isEmpty()).collect(Collectors.toUnmodifiableSet());
    }

    public boolean isBootstrap(String subject) { return bootstrap.contains(subject); }

    public Set<String> bootstrapSubjects() { return bootstrap; }

    /** Empty when the subject has no active assignment: it then has no permission at all. */
    public Optional<OperatorRole> roleOf(String subject) {
        if (subject == null || subject.isBlank()) return Optional.empty();
        if (bootstrap.contains(subject)) return Optional.of(OperatorRole.SUPER_ADMIN);
        return operators.activeRole(subject).flatMap(OperatorRole::fromCode);
    }

    public OperatorMe me(String subject) {
        Optional<OperatorRole> role = roleOf(subject);
        List<String> permissions = role
                .map(r -> Arrays.stream(OperatorPermission.values()).filter(r::allows).map(Enum::name).toList())
                .orElse(List.of());
        return new OperatorMe(subject, role.map(OperatorRole::code).orElse(null), isBootstrap(subject), permissions);
    }
}
