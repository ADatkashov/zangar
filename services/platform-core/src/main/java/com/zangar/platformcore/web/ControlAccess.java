package com.zangar.platformcore.web;

import java.util.Arrays;
import java.util.List;
import java.util.Set;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;

/**
 * Who may use a module's control API, on top of the control audience that the security chain requires. The realm role
 * {@code control} is the gate; the configured subjects narrow it further and are empty by default.
 */
public final class ControlAccess {
    private final Set<String> admins;

    public ControlAccess(String adminSubjects) {
        this.admins = Arrays.stream(adminSubjects.split(",")).map(String::trim).filter(s -> !s.isEmpty())
                .collect(Collectors.toUnmodifiableSet());
    }

    /** Any control operator. */
    public String operator(Jwt token) {
        List<String> roles = token.getClaimAsStringList("roles");
        if (roles == null || !roles.contains("control")) {
            throw forbidden();
        }
        return token.getSubject();
    }

    /** A control operator named for this module. */
    public String admin(Jwt token) {
        String subject = operator(token);
        if (!admins.contains(subject)) {
            throw forbidden();
        }
        return subject;
    }

    private static ApiException forbidden() {
        return new ApiException(HttpStatus.FORBIDDEN, "forbidden", "Access denied");
    }
}
