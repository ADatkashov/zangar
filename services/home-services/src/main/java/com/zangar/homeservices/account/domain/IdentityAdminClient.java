package com.zangar.homeservices.account.domain;

import com.zangar.homeservices.web.ApiException;
import java.time.Instant;
import java.util.List;
import org.springframework.http.HttpStatus;

/**
 * Narrow read/write access to the caller's own Keycloak sessions and credentials, through the Admin REST API
 * with a dedicated service-account client (client_credentials). The resource server still validates user JWTs
 * locally; this client is only used for the account-security screens, is disabled unless every setting is
 * present (503 {@code identity_admin_not_configured}), never retries blindly, and never leaks Keycloak error
 * bodies (502 {@code identity_admin_unavailable} instead). The admin plane additionally requires the edge
 * secret header (F5 guard).
 */
public interface IdentityAdminClient {
    record Session(String id, String ipAddress, Instant start, Instant lastAccess, List<String> clients) {}
    record Credential(String id, String type, String label, Instant createdAt) {}

    List<Session> sessions(String userId);
    void deleteSession(String userId, String sessionId);
    List<Credential> credentials(String userId);
    void deleteCredential(String userId, String credentialId);

    /**
     * The user's verified phone number (B13 invite acceptance), empty when the account has none
     * or it was never phone-verified. The 503/502 honesty contract of the other methods applies.
     */
    default java.util.Optional<String> verifiedPhone(String userId) {
        throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "identity_admin_not_configured", "Identity administration is not configured");
    }

    /** Disables the user so no new sign-in or token refresh succeeds. Idempotent. Same 503/502 contract. */
    default void disableUser(String userId) {
        throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "identity_admin_not_configured", "Identity administration is not configured");
    }
}
