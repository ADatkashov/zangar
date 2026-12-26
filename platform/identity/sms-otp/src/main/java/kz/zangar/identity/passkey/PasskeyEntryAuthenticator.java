package kz.zangar.identity.passkey;

import kz.zangar.identity.otp.KeycloakStore;
import org.jboss.logging.Logger;
import org.keycloak.authentication.AuthenticationFlowContext;
import org.keycloak.authentication.Authenticator;
import org.keycloak.authentication.authenticators.browser.WebAuthnPasswordlessAuthenticator;
import org.keycloak.models.KeycloakSession;
import org.keycloak.models.RealmModel;
import org.keycloak.models.UserModel;
import org.keycloak.models.UserSessionModel;
import org.keycloak.sessions.AuthenticationSessionModel;

/**
 * First ALTERNATIVE step of the consumer, Business and Pro browser flows. It only acts when the app asked for it in the
 * authorization request and otherwise steps aside, so SSO, phone sign-in and "try another way" stay as they were.
 * <ul>
 *   <li>{@code zangar_passkey=1}: go straight to Keycloak's passwordless WebAuthn challenge (the system passkey sheet), even
 *       when the browser still holds an SSO cookie. Verification is Keycloak's own, unchanged.</li>
 *   <li>{@code zangar_handoff=<ticket>}: the app's own fresh sign-in, carried into the browser for passkey registration (see
 *       {@link PasskeyHandoff}). A session made this way cannot mint another ticket.</li>
 * </ul>
 * It delegates to Keycloak's authenticator instead of extending it: a {@code CredentialValidator} step would be merged
 * with the flow's own WebAuthn step (same credential type) and never invoked.
 */
public class PasskeyEntryAuthenticator implements Authenticator {
    private static final Logger LOG = Logger.getLogger(PasskeyEntryAuthenticator.class);
    /** Keycloak keeps unknown authorization request parameters as client notes with this prefix. */
    private static final String PARAM = "client_request_param_";
    private static final String CHALLENGE_NOTE = "code_challenge";
    static final String HANDOFF_SESSION_NOTE = "zangar.handoff";

    private final WebAuthnPasswordlessAuthenticator webauthn;

    public PasskeyEntryAuthenticator(KeycloakSession session) { this.webauthn = new WebAuthnPasswordlessAuthenticator(session); }

    @Override public boolean requiresUser() { return false; }

    @Override public void authenticate(AuthenticationFlowContext ctx) {
        AuthenticationSessionModel auth = ctx.getAuthenticationSession();
        String ticket = auth.getClientNote(PARAM + "zangar_handoff");
        if (ticket != null) {
            handoff(ctx, ticket);
        } else if (passkeyRequested(auth)) {
            ctx.form().setAttribute("zangarAutoPasskey", true);
            webauthn.authenticate(ctx);
        } else {
            ctx.attempted();
        }
    }

    @Override public void action(AuthenticationFlowContext ctx) {
        if (passkeyRequested(ctx.getAuthenticationSession())) {
            webauthn.action(ctx);
        } else {
            ctx.attempted();
        }
    }

    private static boolean passkeyRequested(AuthenticationSessionModel auth) {
        return "1".equals(auth.getClientNote(PARAM + "zangar_passkey"));
    }

    private void handoff(AuthenticationFlowContext ctx, String raw) {
        AuthenticationSessionModel auth = ctx.getAuthenticationSession();
        PasskeyHandoff.Ticket t = new PasskeyHandoff(new KeycloakStore(ctx.getSession().singleUseObjects())).consume(raw);
        // Anything that does not match falls through to the ordinary sign-in screens: never an error that reveals why.
        if (t == null || !t.clientId().equals(auth.getClient().getClientId())
                || !t.codeChallenge().equals(auth.getClientNote(CHALLENGE_NOTE))) {
            ctx.attempted();
            return;
        }
        UserModel user = ctx.getSession().users().getUserById(ctx.getRealm(), t.userId());
        UserSessionModel source = ctx.getSession().sessions().getUserSession(ctx.getRealm(), t.sessionId());
        if (user == null || !user.isEnabled() || source == null || !source.getUser().getId().equals(user.getId())) {
            ctx.attempted();
            return;
        }
        LOG.debug("passkey handoff accepted");
        auth.setUserSessionNote(HANDOFF_SESSION_NOTE, "1");
        ctx.setUser(user);
        ctx.success();
    }

    @Override public boolean configuredFor(KeycloakSession session, RealmModel realm, UserModel user) { return true; }

    @Override public void setRequiredActions(KeycloakSession session, RealmModel realm, UserModel user) {}

    @Override public void close() {}
}
