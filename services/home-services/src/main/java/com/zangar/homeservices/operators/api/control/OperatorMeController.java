package com.zangar.homeservices.operators.api.control;

import com.zangar.homeservices.operators.application.OperatorDirectory;
import com.zangar.homeservices.operators.domain.OperatorPermission;
import com.zangar.homeservices.operators.domain.OperatorRole;
import java.util.Arrays;
import java.util.List;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** The caller's own operator role and permissions: the app shows/hides sections from this; the server enforces every call. */
@RestController
@RequestMapping("/api/v1/control")
class OperatorMeController {
    private final OperatorDirectory directory;

    OperatorMeController(OperatorDirectory directory) { this.directory = directory; }

    record Me(String subject, String role, boolean bootstrap, List<String> permissions) {}

    @GetMapping("/me")
    @PreAuthorize("hasAuthority('ROLE_control')")
    Me me(@AuthenticationPrincipal Jwt jwt) {
        var role = directory.roleOf(jwt.getSubject());
        List<String> permissions = role.map(r -> Arrays.stream(OperatorPermission.values()).filter(r::allows).map(Enum::name).toList())
                .orElse(List.of());
        return new Me(jwt.getSubject(), role.map(OperatorRole::code).orElse(null), directory.isBootstrap(jwt.getSubject()), permissions);
    }
}
