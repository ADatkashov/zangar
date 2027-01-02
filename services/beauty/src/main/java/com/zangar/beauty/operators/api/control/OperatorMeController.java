package com.zangar.beauty.operators.api.control;

import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.operators.application.OperatorDirectory;
import com.zangar.beauty.operators.domain.OperatorMe;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

/** The app shows or hides sections from this; the server still enforces every call. */
@RestController
@Routed(Routed.By.PRIMARY)
public class OperatorMeController {
    private final OperatorDirectory directory;

    public OperatorMeController(OperatorDirectory directory) { this.directory = directory; }

    @GetMapping("/api/v1/control/me")
    @PreAuthorize("hasAuthority('ROLE_control')")
    OperatorMe me(@AuthenticationPrincipal Jwt jwt) {
        return directory.me(jwt.getSubject());
    }
}
