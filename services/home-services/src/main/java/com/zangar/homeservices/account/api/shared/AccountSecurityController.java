package com.zangar.homeservices.account.api.shared;

import com.zangar.homeservices.account.application.AccountSecurityService;
import com.zangar.homeservices.account.application.AccountSecurityService.CredentialView;
import com.zangar.homeservices.account.application.AccountSecurityService.SessionView;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/**
 * The caller's own account security (refs 38-40): active sessions and sign-in credentials via the Identity
 * admin seam. The Keycloak user id is always the token subject — never request input — so one consumer can
 * only ever see and revoke their own sessions and credentials.
 */
@RestController
class AccountSecurityController {
    private final AccountSecurityService security;

    AccountSecurityController(AccountSecurityService security) {
        this.security = security;
    }

    @GetMapping("/api/v1/me/security/sessions")
    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_control')")
    List<SessionView> sessions(@AuthenticationPrincipal Jwt jwt) {
        String sid = jwt.getClaimAsString("sid");
        return security.sessions(jwt.getSubject(), sid);
    }

    /** Ends one session of the caller (the current one included: the next refresh then fails and the app signs out). */
    @DeleteMapping("/api/v1/me/security/sessions/{sessionId}")
    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_control')")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void deleteSession(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID sessionId) {
        security.deleteSession(jwt.getSubject(), sessionId);
    }

    /** Ends every session of the caller except the current one (the token's sid). */
    @DeleteMapping("/api/v1/me/security/sessions")
    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_control')")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void deleteOtherSessions(@AuthenticationPrincipal Jwt jwt) {
        String sid = jwt.getClaimAsString("sid");
        security.deleteOtherSessions(jwt.getSubject(), sid);
    }

    @GetMapping("/api/v1/me/security/credentials")
    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_control')")
    List<CredentialView> credentials(@AuthenticationPrincipal Jwt jwt) {
        return security.credentials(jwt.getSubject());
    }

    /**
     * Removes one of the caller's credentials. The password-type credential backs phone-OTP sign-in and is
     * protected: deleting it would lock the account out, so the server refuses (409 credential_protected). Passkeys are refused
     * here (Identity removes them) and the rest needs a recent sign-in: see {@link AccountSecurityService#deleteCredential}.
     */
    @DeleteMapping("/api/v1/me/security/credentials/{credentialId}")
    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_control')")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void deleteCredential(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID credentialId) {
        security.deleteCredential(jwt.getSubject(), jwt.getClaimAsInstant("auth_time"), credentialId);
    }
}
