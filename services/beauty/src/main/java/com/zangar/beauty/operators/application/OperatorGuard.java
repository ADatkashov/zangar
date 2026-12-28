package com.zangar.beauty.operators.application;

import com.zangar.beauty.operators.domain.OperatorPermission;
import java.util.Arrays;
import org.springframework.security.core.Authentication;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;

/**
 * Method-security bridge: {@code @PreAuthorize("... and @operators.can(authentication, 'CATALOG_WRITE')")}. The realm
 * role {@code control} is still required; the permission only narrows it. Unknown names fail closed.
 */
@Component("operators")
public class OperatorGuard {
    private final OperatorDirectory directory;

    OperatorGuard(OperatorDirectory directory) { this.directory = directory; }

    public boolean can(Authentication auth, String permission) {
        if (auth == null || !(auth.getPrincipal() instanceof Jwt jwt)) return false;
        if (auth.getAuthorities().stream().noneMatch(a -> "ROLE_control".equals(a.getAuthority()))) return false;
        return Arrays.stream(OperatorPermission.values()).filter(p -> p.name().equals(permission)).findFirst()
                .map(needed -> directory.roleOf(jwt.getSubject()).map(r -> r.allows(needed)).orElse(false))
                .orElse(false);
    }
}
