package com.zangar.beauty.operators.api.control;

import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.operators.application.AdminService;
import com.zangar.beauty.operators.domain.OperatorPage;
import com.zangar.beauty.operators.domain.OperatorView;
import com.zangar.beauty.web.PageQuery;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Administrators of Control (ADR-016). super_admin only; every write is audited. */
@RestController
@Routed(Routed.By.PRIMARY)
public class AdminsController {
    private static final String MANAGE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'ADMINS_MANAGE')";

    private final AdminService admins;

    public AdminsController(AdminService admins) { this.admins = admins; }

    public record InviteOperator(@NotBlank @Size(max = 128) String subject, @NotBlank @Size(max = 80) String displayName,
                                 @NotBlank @Size(max = 20) String role) {}

    public record ChangeRole(@NotBlank @Size(max = 20) String role, @Size(max = 500) String reason) {}

    public record ActivationReason(@Size(max = 500) String reason) {}

    @GetMapping("/api/v1/control/admins")
    @PreAuthorize(MANAGE)
    OperatorPage list(@RequestParam(defaultValue = "0") int page, @RequestParam(defaultValue = "20") int size) {
        return admins.list(new PageQuery(page, size));
    }

    @PostMapping("/api/v1/control/admins")
    @PreAuthorize(MANAGE)
    ResponseEntity<OperatorView> invite(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody InviteOperator body) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(admins.invite(jwt, body.subject(), body.displayName(), body.role()));
    }

    @PutMapping("/api/v1/control/admins/{subject}/role")
    @PreAuthorize(MANAGE)
    OperatorView changeRole(@AuthenticationPrincipal Jwt jwt, @PathVariable String subject, @Valid @RequestBody ChangeRole body) {
        return admins.changeRole(jwt, subject, body.role(), body.reason());
    }

    @PostMapping("/api/v1/control/admins/{subject}/deactivate")
    @PreAuthorize(MANAGE)
    OperatorView deactivate(@AuthenticationPrincipal Jwt jwt, @PathVariable String subject,
                            @Valid @RequestBody(required = false) ActivationReason body) {
        return admins.setActive(jwt, subject, false, body == null ? null : body.reason());
    }

    @PostMapping("/api/v1/control/admins/{subject}/activate")
    @PreAuthorize(MANAGE)
    OperatorView activate(@AuthenticationPrincipal Jwt jwt, @PathVariable String subject,
                          @Valid @RequestBody(required = false) ActivationReason body) {
        return admins.setActive(jwt, subject, true, body == null ? null : body.reason());
    }
}
