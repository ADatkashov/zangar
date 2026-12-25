package com.zangar.homeservices.account.api;

import com.zangar.homeservices.account.infrastructure.IdentityAdminClient;
import com.zangar.homeservices.account.infrastructure.IdentityAdminClient.Credential;
import com.zangar.homeservices.account.infrastructure.IdentityAdminClient.Session;
import com.zangar.homeservices.web.ApiException;
import java.time.format.DateTimeFormatter;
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
    private final IdentityAdminClient identities;

    AccountSecurityController(IdentityAdminClient identities) {
        this.identities = identities;
    }

    record SessionView(String id, String ipAddress, String startedAt, String lastAccessAt, List<String> clients, boolean current) {}
    record CredentialView(String id, String type, String label, String createdAt) {}

    private static String iso(java.time.Instant i) {
        return i == null ? null : DateTimeFormatter.ISO_INSTANT.format(i);
    }

    private static SessionView view(Session s, String currentSid) {
        return new SessionView(s.id(), s.ipAddress(), iso(s.start()), iso(s.lastAccess()), s.clients(), s.id().equals(currentSid));
    }

    @GetMapping("/api/v1/me/security/sessions")
    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_control')")
    List<SessionView> sessions(@AuthenticationPrincipal Jwt jwt) {
        String sid = jwt.getClaimAsString("sid");
        return identities.sessions(jwt.getSubject()).stream().map(s -> view(s, sid)).toList();
    }

    /** Ends one session of the caller (the current one included: the next refresh then fails and the app signs out). */
    @DeleteMapping("/api/v1/me/security/sessions/{sessionId}")
    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_control')")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void deleteSession(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID sessionId) {
        identities.deleteSession(jwt.getSubject(), sessionId.toString());
    }

    /** Ends every session of the caller except the current one (the token's sid). */
    @DeleteMapping("/api/v1/me/security/sessions")
    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_control')")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void deleteOtherSessions(@AuthenticationPrincipal Jwt jwt) {
        String sid = jwt.getClaimAsString("sid");
        String me = jwt.getSubject();
        for (Session s : identities.sessions(me)) {
            if (!s.id().equals(sid)) identities.deleteSession(me, s.id());
        }
    }

    @GetMapping("/api/v1/me/security/credentials")
    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_control')")
    List<CredentialView> credentials(@AuthenticationPrincipal Jwt jwt) {
        return identities.credentials(jwt.getSubject()).stream()
                .map(c -> new CredentialView(c.id(), c.type(), c.label(), iso(c.createdAt()))).toList();
    }

    /**
     * Removes one of the caller's credentials. The password-type credential backs phone-OTP sign-in and is
     * protected: deleting it would lock the account out, so the server refuses (409 credential_protected).
     */
    @DeleteMapping("/api/v1/me/security/credentials/{credentialId}")
    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_control')")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void deleteCredential(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID credentialId) {
        String me = jwt.getSubject();
        Credential target = identities.credentials(me).stream()
                .filter(c -> c.id().equals(credentialId.toString())).findFirst()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "credential_not_found", "Credential not found"));
        if ("password".equals(target.type())) {
            throw new ApiException(HttpStatus.CONFLICT, "credential_protected", "The sign-in credential cannot be removed");
        }
        identities.deleteCredential(me, target.id());
    }
}
