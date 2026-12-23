package com.zangar.homeservices.operators;

import com.zangar.homeservices.operators.AdminDtos.*;
import com.zangar.homeservices.web.ApiException;
import jakarta.validation.Valid;
import java.util.Set;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Administrators section (slots 102-105). super_admin only; every write is audited (ADR-016). */
@RestController
@RequestMapping("/api/v1/control/admins")
class AdminsController {
    private static final String MANAGE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'ADMINS_MANAGE')";
    private static final Set<String> ROLES = Set.of("super_admin", "support", "finance", "catalog", "analyst");

    private final AdminService admins;

    AdminsController(AdminService admins) { this.admins = admins; }

    @GetMapping
    @PreAuthorize(MANAGE)
    OperatorPage list(@RequestParam(required = false) String role, @RequestParam(required = false) Boolean active,
                      @RequestParam(defaultValue = "") String q, @RequestParam(defaultValue = "20") int limit,
                      @RequestParam(defaultValue = "0") int offset) {
        if (limit < 1 || limit > 100 || offset < 0 || q.length() > 128 || (role != null && !ROLES.contains(role))) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_admins_query",
                    "limit 1-100, offset >= 0, a known role and q up to 128 characters are required");
        }
        return admins.list(role, active, q, limit, offset);
    }

    @PostMapping
    @PreAuthorize(MANAGE)
    ResponseEntity<OperatorView> invite(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody InviteOperator body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(admins.invite(jwt, body));
    }

    @PutMapping("/{subject}/role")
    @PreAuthorize(MANAGE)
    OperatorView changeRole(@AuthenticationPrincipal Jwt jwt, @PathVariable String subject, @Valid @RequestBody ChangeRole body) {
        return admins.changeRole(jwt, subject, body);
    }

    @PostMapping("/{subject}/deactivate")
    @PreAuthorize(MANAGE)
    OperatorView deactivate(@AuthenticationPrincipal Jwt jwt, @PathVariable String subject, @Valid @RequestBody(required = false) Reason body) {
        return admins.deactivate(jwt, subject, body);
    }

    @PostMapping("/{subject}/activate")
    @PreAuthorize(MANAGE)
    OperatorView activate(@AuthenticationPrincipal Jwt jwt, @PathVariable String subject, @Valid @RequestBody(required = false) Reason body) {
        return admins.activate(jwt, subject, body);
    }
}
