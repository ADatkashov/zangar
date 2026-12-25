package com.zangar.homeservices.operators.api;

import com.zangar.homeservices.analytics.application.ReportCsv;
import com.zangar.homeservices.operators.application.AdminDtos.*;
import com.zangar.homeservices.operators.application.AdminService;
import com.zangar.homeservices.web.ApiException;
import jakarta.validation.Valid;
import java.nio.charset.StandardCharsets;
import java.util.Set;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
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
        if (limit < 1 || limit > 100 || offset < 0) throw invalidQuery();
        check(role, q);
        return admins.list(role, active, q, limit, offset);
    }

    private static void check(String role, String q) {
        if (q.length() > 128 || (role != null && !ROLES.contains(role))) throw invalidQuery();
    }

    private static ApiException invalidQuery() {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_admins_query",
                "limit 1-100, offset >= 0, a known role and q up to 128 characters are required");
    }

    @GetMapping("/export")
    @PreAuthorize(MANAGE)
    ResponseEntity<byte[]> export(@AuthenticationPrincipal Jwt jwt, @RequestParam(required = false) String role,
                                  @RequestParam(required = false) Boolean active, @RequestParam(defaultValue = "") String q) {
        check(role, q);
        AdminService.Export out = admins.export(jwt, role, active, q);
        return ResponseEntity.ok().contentType(new MediaType("text", "csv", StandardCharsets.UTF_8))
                .header("Content-Disposition", "attachment; filename=\"administrators.csv\"")
                .header("X-Report-Rows", String.valueOf(out.rows().size()))
                .header("X-Report-Truncated", String.valueOf(out.truncated()))
                .header("Cache-Control", "no-store")
                .body(ReportCsv.render(out.header(), out.rows()));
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
