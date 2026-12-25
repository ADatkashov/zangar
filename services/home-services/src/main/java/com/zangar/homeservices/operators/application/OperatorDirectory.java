package com.zangar.homeservices.operators.application;

import com.zangar.homeservices.operators.domain.OperatorRole;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.stream.Collectors;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;

/**
 * Resolves the operator role of a Keycloak subject on every request (no cache), so deactivation and role changes apply
 * immediately instead of after the access-token lifetime. Bootstrap subjects (deployment configuration, never data) are
 * always super_admin: they are the recovery path when no active super_admin row exists.
 */
@Component
public class OperatorDirectory {
    private final JdbcClient db;
    private final Set<String> bootstrap;

    OperatorDirectory(JdbcClient db, @Value("${zangar.control.bootstrap-super-admins:}") List<String> bootstrap) {
        this.db = db;
        this.bootstrap = bootstrap.stream().map(String::strip).filter(s -> !s.isEmpty()).collect(Collectors.toUnmodifiableSet());
    }

    public boolean isBootstrap(String subject) { return bootstrap.contains(subject); }

    public Set<String> bootstrapSubjects() { return bootstrap; }

    /** Empty when the subject has no active operator assignment: it then has no fine-grained permission at all. */
    public Optional<OperatorRole> roleOf(String subject) {
        if (subject == null || subject.isBlank()) return Optional.empty();
        if (bootstrap.contains(subject)) return Optional.of(OperatorRole.SUPER_ADMIN);
        return db.sql("SELECT role FROM control_operator WHERE subject = :s AND active").param("s", subject)
                .query(String.class).optional().flatMap(OperatorRole::fromCode);
    }
}
