package com.zangar.homeservices.operators.application;

import com.zangar.homeservices.operators.domain.OperatorPermission;
import com.zangar.homeservices.operators.domain.OperatorRole;
import com.zangar.homeservices.web.ApiException;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;

/**
 * Method-security bridge: {@code @PreAuthorize("@operators.can(authentication, 'CLIENTS_BLOCK')")}. The realm role
 * {@code control} (and the control audience, enforced by the filter chain) is still required; the permission narrows it.
 * Unknown permission names and every error fail closed.
 */
@Component("operators")
public class OperatorGuard {
    private final OperatorDirectory directory;

    OperatorGuard(OperatorDirectory directory) { this.directory = directory; }

    public boolean can(Authentication auth, String permission) {
        if (auth == null || !(auth.getPrincipal() instanceof Jwt jwt)) return false;
        if (auth.getAuthorities().stream().noneMatch(a -> "ROLE_control".equals(a.getAuthority()))) return false;
        OperatorPermission needed;
        try {
            needed = OperatorPermission.valueOf(permission);
        } catch (IllegalArgumentException e) {
            return false;
        }
        return directory.roleOf(jwt.getSubject()).map(r -> r.allows(needed)).orElse(false);
    }

    /** Role of the caller for audit rows; only called after {@link #can} succeeded. */
    public OperatorRole roleOrDeny(Jwt jwt) {
        return directory.roleOf(jwt.getSubject())
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "forbidden", "Access denied"));
    }
}
