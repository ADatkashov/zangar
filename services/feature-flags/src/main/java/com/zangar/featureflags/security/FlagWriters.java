package com.zangar.featureflags.security;

import java.util.List;
import java.util.Set;
import java.util.stream.Collectors;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.security.core.Authentication;
import org.springframework.stereotype.Component;

/**
 * Who may change a flag: only the bootstrap super admins (deployment configuration, never data), the same subjects
 * the other services treat as super_admin. A flag can switch a whole direction off, so the role `control` alone is
 * not enough. Fail closed: with nothing configured nobody can write.
 */
@Component
public class FlagWriters {
    private final Set<String> subjects;

    FlagWriters(@Value("${zangar.control.bootstrap-super-admins:}") List<String> bootstrap) {
        this.subjects = bootstrap.stream().map(String::strip).filter(s -> !s.isEmpty()).collect(Collectors.toUnmodifiableSet());
    }

    public boolean allows(Authentication authentication) {
        return authentication != null && authentication.getName() != null && subjects.contains(authentication.getName());
    }
}
