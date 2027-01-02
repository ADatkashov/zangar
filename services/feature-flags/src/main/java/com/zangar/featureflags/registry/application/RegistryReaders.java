package com.zangar.featureflags.registry.application;

import java.util.List;
import java.util.Set;
import java.util.stream.Collectors;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.security.core.Authentication;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;

/**
 * Permission to read the shard registry: the control role alone is not enough, the operator's token subject must be
 * listed in the deployment configuration. Empty by default, so nobody reads it until the owner names someone.
 */
@Component("registryReaders")
public class RegistryReaders {
    private final Set<String> subjects;

    RegistryReaders(@Value("${zangar.registry.reader-subjects:}") List<String> subjects) {
        this.subjects = subjects.stream().map(String::strip).filter(s -> !s.isEmpty())
                .collect(Collectors.toUnmodifiableSet());
    }

    public boolean can(Authentication auth) {
        return auth != null && auth.getPrincipal() instanceof Jwt jwt && jwt.getSubject() != null
                && subjects.contains(jwt.getSubject());
    }
}
