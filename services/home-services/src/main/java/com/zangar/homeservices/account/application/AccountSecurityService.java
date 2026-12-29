package com.zangar.homeservices.account.application;

import com.zangar.homeservices.shared.SecurityEvents;
import com.zangar.homeservices.account.domain.IdentityAdminClient;
import com.zangar.homeservices.account.domain.IdentityAdminClient.Credential;
import com.zangar.homeservices.account.domain.IdentityAdminClient.Session;
import com.zangar.homeservices.web.ApiException;
import java.time.Duration;
import java.time.Instant;
import java.time.format.DateTimeFormatter;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/** A user's own sessions and sign-in credentials. {@code me} is always the token subject. */
@Service
public class AccountSecurityService {
    private final IdentityAdminClient identities;

    private final SecurityEvents events;

    AccountSecurityService(IdentityAdminClient identities, SecurityEvents events) {
        this.identities = identities;
        this.events = events;
    }

    public record SessionView(String id, String ipAddress, String startedAt, String lastAccessAt, List<String> clients, boolean current) {}
    public record CredentialView(String id, String type, String label, String createdAt) {}

    private static String iso(Instant i) {
        return i == null ? null : DateTimeFormatter.ISO_INSTANT.format(i);
    }

    private static SessionView view(Session s, String currentSid) {
        return new SessionView(s.id(), s.ipAddress(), iso(s.start()), iso(s.lastAccess()), s.clients(), s.id().equals(currentSid));
    }

    public List<SessionView> sessions(String me, String sid) {
        return identities.sessions(me).stream().map(s -> view(s, sid)).toList();
    }

    public void deleteSession(String me, UUID sessionId) {
        identities.deleteSession(me, sessionId.toString());
        revoked("session.revoke", me);
    }

    /** Ends every session except {@code sid}. */
    public void deleteOtherSessions(String me, String sid) {
        boolean any = false;
        for (Session s : identities.sessions(me)) {
            if (s.id().equals(sid)) continue;
            try {
                identities.deleteSession(me, s.id());
                any = true;
            } catch (ApiException e) {
                if (!"session_not_found".equals(e.code())) throw e; // it ended by itself: carry on with the rest
            }
            }
        }
        if (any) revoked("session.revoke_others", me);
    }

    private void revoked(String action, String me) {
        events.record(SecurityEvents.Event.of(SecurityEvents.Type.SESSION_REVOKED, action, "account", me));
    }

    public List<CredentialView> credentials(String me) {
        return identities.credentials(me).stream()
                .map(c -> new CredentialView(c.id(), c.type(), c.label(), iso(c.createdAt()))).toList();
    }

    /** How recent the sign-in must be to remove a credential: the same window as Keycloak's own actions. */
    private static final Duration FRESH_SIGN_IN = Duration.ofMinutes(5);

    /**
     * The password-type credential backs phone-OTP sign-in and is protected (409 credential_protected). Passkeys are removed
     * only through Identity, which verifies a recent sign-in in the session itself (409 passkey_managed_by_identity). Anything
     * else (e.g. an operator's authenticator app) needs a sign-in at most five minutes old (409 reauth_required).
     */
    public void deleteCredential(String me, Instant signedInAt, UUID credentialId) {
        Credential target = identities.credentials(me).stream()
                .filter(c -> c.id().equals(credentialId.toString())).findFirst()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "credential_not_found", "Credential not found"));
        if ("password".equals(target.type())) {
            throw new ApiException(HttpStatus.CONFLICT, "credential_protected", "The sign-in credential cannot be removed");
        }
        if ("webauthn-passwordless".equals(target.type())) {
            throw new ApiException(HttpStatus.CONFLICT, "passkey_managed_by_identity", "Passkeys are removed through Identity");
        }
        if (signedInAt == null || signedInAt.isBefore(Instant.now().minus(FRESH_SIGN_IN))) {
            throw new ApiException(HttpStatus.CONFLICT, "reauth_required", "Sign in again to remove this credential");
        }
        identities.deleteCredential(me, target.id());
    }
}
