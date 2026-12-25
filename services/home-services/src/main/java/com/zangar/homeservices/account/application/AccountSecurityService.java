package com.zangar.homeservices.account.application;

import com.zangar.homeservices.account.domain.IdentityAdminClient;
import com.zangar.homeservices.account.domain.IdentityAdminClient.Credential;
import com.zangar.homeservices.account.domain.IdentityAdminClient.Session;
import com.zangar.homeservices.web.ApiException;
import java.time.format.DateTimeFormatter;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/** A user's own sessions and sign-in credentials. {@code me} is always the token subject. */
@Service
public class AccountSecurityService {
    private final IdentityAdminClient identities;

    AccountSecurityService(IdentityAdminClient identities) {
        this.identities = identities;
    }

    public record SessionView(String id, String ipAddress, String startedAt, String lastAccessAt, List<String> clients, boolean current) {}
    public record CredentialView(String id, String type, String label, String createdAt) {}

    private static String iso(java.time.Instant i) {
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
    }

    /** Ends every session except {@code sid}. */
    public void deleteOtherSessions(String me, String sid) {
        for (Session s : identities.sessions(me)) {
            if (!s.id().equals(sid)) identities.deleteSession(me, s.id());
        }
    }

    public List<CredentialView> credentials(String me) {
        return identities.credentials(me).stream()
                .map(c -> new CredentialView(c.id(), c.type(), c.label(), iso(c.createdAt()))).toList();
    }

    /** The password-type credential backs phone-OTP sign-in and is protected (409 credential_protected). */
    public void deleteCredential(String me, UUID credentialId) {
        Credential target = identities.credentials(me).stream()
                .filter(c -> c.id().equals(credentialId.toString())).findFirst()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "credential_not_found", "Credential not found"));
        if ("password".equals(target.type())) {
            throw new ApiException(HttpStatus.CONFLICT, "credential_protected", "The sign-in credential cannot be removed");
        }
        identities.deleteCredential(me, target.id());
    }
}
