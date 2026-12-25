package com.zangar.homeservices.account.api.client;

import com.zangar.homeservices.account.application.AccountDeletionService;
import com.zangar.homeservices.account.application.AccountDeletionService.DeletionView;
import jakarta.validation.Valid;
import jakarta.validation.constraints.AssertTrue;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** The signed-in user asks for, checks or withdraws the deletion of their own account. */
@RestController
@RequestMapping("/api/v1/me/account-deletion")
class AccountDeletionController {
    private final AccountDeletionService service;

    AccountDeletionController(AccountDeletionService service) { this.service = service; }

    record DeletionInput(@AssertTrue boolean confirm) {}

    @GetMapping
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    DeletionView get(@AuthenticationPrincipal Jwt jwt) { return service.status(jwt.getSubject()); }

    @PostMapping
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    DeletionView request(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody DeletionInput in) {
        return service.request(jwt.getSubject());
    }

    @DeleteMapping
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    DeletionView cancel(@AuthenticationPrincipal Jwt jwt) { return service.cancel(jwt.getSubject()); }
}
