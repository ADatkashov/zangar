package kz.zangar.identity.otp;

import org.keycloak.models.AuthenticationExecutionModel;
import org.keycloak.models.AuthenticationFlowModel;
import org.keycloak.models.AuthenticatorConfigModel;
import org.keycloak.models.ClientModel;
import org.keycloak.models.RealmModel;

/**
 * The native endpoint must apply EXACTLY the limits and rules of the client's browser flow, so it reads the configuration of the
 * `zangar-phone-otp` step of that flow (code length, TTL, cooldown, attempts, send limits, self-registration). If the step cannot be
 * found or is disabled, the native endpoint does not exist for that client (fail closed).
 */
final class FlowOtpConfig {
    private FlowOtpConfig() {}

    static OtpConfig resolve(RealmModel realm, ClientModel client) {
        String flowId = client.getAuthenticationFlowBindingOverride("browser");
        if (flowId == null || flowId.isBlank()) {
            AuthenticationFlowModel def = realm.getBrowserFlow();
            if (def == null) return null;
            flowId = def.getId();
        }
        return find(realm, flowId, 0);
    }

    private static OtpConfig find(RealmModel realm, String flowId, int depth) {
        if (depth > 6) return null;
        for (AuthenticationExecutionModel e : realm.getAuthenticationExecutionsStream(flowId).toList()) {
            if (e.getRequirement() == AuthenticationExecutionModel.Requirement.DISABLED) continue;
            if (e.isAuthenticatorFlow()) {
                OtpConfig c = find(realm, e.getFlowId(), depth + 1);
                if (c != null) return c;
            } else if (PhoneOtpAuthenticatorFactory.ID.equals(e.getAuthenticator())) {
                AuthenticatorConfigModel cm = e.getAuthenticatorConfig() == null ? null : realm.getAuthenticatorConfigById(e.getAuthenticatorConfig());
                return OtpConfig.from(cm == null ? null : cm.getConfig());
            }
        }
        return null;
    }
}
