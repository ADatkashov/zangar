package kz.zangar.identity.passkey;

import kz.zangar.identity.otp.KeycloakStore;
import jakarta.ws.rs.core.Response;
import org.jboss.logging.Logger;
import org.keycloak.authentication.AuthenticationFlowContext;
import org.keycloak.authentication.AuthenticationFlowError;
import org.keycloak.authentication.Authenticator;
import org.keycloak.authentication.authenticators.browser.WebAuthnPasswordlessAuthenticator;
import org.keycloak.models.Constants;
import org.keycloak.models.KeycloakSession;
import org.keycloak.models.RealmModel;
import org.keycloak.models.UserModel;
import org.keycloak.models.UserSessionModel;
import org.keycloak.services.managers.AuthenticationManager;
import org.keycloak.sessions.AuthenticationSessionModel;

/**
 * First ALTERNATIVE step of the consumer, Business and Pro browser flows. It only acts when the app asked for it in the
 * authorization request and otherwise steps aside, so SSO, phone sign-in and "try another way" stay as they were.
 * <ul>
 *   <li>{@code zangar_passkey=1}: go straight to Keycloak's passwordless WebAuthn challenge (the system passkey sheet), even
 *       when the browser still holds an SSO cookie. Verification is Keycloak's own, unchanged.</li>
 *   <li>{@code zangar_handoff=<ticket>}: the app's own fresh sign-in, carried into the browser ONLY to register a passkey
 *       (see {@link PasskeyHandoff}). The session made this way is marked: its tokens carry no roles or audience
 *       ({@link PasskeyHandoffMapper}), it can neither delete passkeys nor mint tickets, and it is never reused for single
 *       sign-on. Required actions and the flow's role gate run after this step as after any other.</li>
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
    static final String REGISTER_ACTION = "webauthn-register-passwordless";

    private final WebAuthnPasswordlessAuthenticator webauthn;

    public PasskeyEntryAuthenticator(KeycloakSession session) { this.webauthn = new WebAuthnPasswordlessAuthenticator(session); }

    @Override public boolean requiresUser() { return false; }

    @Override public void authenticate(AuthenticationFlowContext ctx) {
        AuthenticationSessionModel auth = ctx.getAuthenticationSession();
        AuthenticationManager.AuthResult cookie = browserSession(ctx);
        String ticket = auth.getClientNote(PARAM + "zangar_handoff");
        if (ticket != null) {
            handoff(ctx, ticket, cookie);
        } else if (passkeyRequested(auth)) {
            ctx.form().setAttribute("zangarAutoPasskey", true);
            webauthn.authenticate(ctx);
        } else {
            ctx.attempted();
        }
    }

    /** The browser's SSO session, if it is a real sign-in. A handoff session is ended here so that no later request can use it. */
    private static AuthenticationManager.AuthResult browserSession(AuthenticationFlowContext ctx) {
        KeycloakSession session = ctx.getSession();
        AuthenticationManager.AuthResult cookie = AuthenticationManager.authenticateIdentityCookie(session, ctx.getRealm(), true);
        if (cookie == null || cookie.session() == null || cookie.session().getNote(HANDOFF_SESSION_NOTE) == null) return cookie;
        AuthenticationManager.backchannelLogout(session, cookie.session(), true);
        AuthenticationManager.expireIdentityCookie(session);
        return null;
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

    private void handoff(AuthenticationFlowContext ctx, String raw, AuthenticationManager.AuthResult cookie) {
        AuthenticationSessionModel auth = ctx.getAuthenticationSession();
        // Consumed before any check: a ticket presented in the wrong way is spent.
        PasskeyHandoff.Ticket t = new PasskeyHandoff(new KeycloakStore(ctx.getSession().singleUseObjects())).consume(raw);
        // Anything that does not match falls through to the ordinary sign-in screens: never an error that reveals why.
        if (t == null || !REGISTER_ACTION.equals(auth.getClientNote(Constants.KC_ACTION))
                || !t.clientId().equals(auth.getClient().getClientId())
                || !t.codeChallenge().equals(auth.getClientNote(CHALLENGE_NOTE))) {
            ctx.attempted();
            return;
        }
        // The browser already holds a real session. Same user: Keycloak's cookie step and its own re-authentication rule
        // apply, and that session is never marked. Another user: stop here, or the key would be registered on that account.
        if (cookie != null) {
            if (cookie.user().getId().equals(t.userId())) ctx.attempted();
            else refuseOtherAccount(ctx);
            return;
        }
        UserModel user = ctx.getSession().users().getUserById(ctx.getRealm(), t.userId());
        UserSessionModel source = ctx.getSession().sessions().getUserSession(ctx.getRealm(), t.sessionId());
        if (user == null || !user.isEnabled() || source == null || !source.getUser().getId().equals(user.getId())
                || !AuthenticationManager.isSessionValid(ctx.getRealm(), source)) {
            ctx.attempted();
            return;
        }
        LOG.debug("passkey handoff accepted");
        auth.setUserSessionNote(HANDOFF_SESSION_NOTE, "1");
        ctx.setUser(user);
        ctx.success();
    }

    /**
     * A page, not a bare failure: Keycloak would skip a failed ALTERNATIVE step and go on to the cookie step. The browser
     * forgets the other account (its server session is left alone), so the next attempt starts clean.
     */
    private static void refuseOtherAccount(AuthenticationFlowContext ctx) {
        AuthenticationManager.expireIdentityCookie(ctx.getSession());
        AuthenticationManager.expireAuthSessionCookie(ctx.getSession());
        Response page = ctx.form().setError("zangarOtherAccount").createErrorPage(Response.Status.CONFLICT);
        ctx.failureChallenge(AuthenticationFlowError.USER_CONFLICT, page);
    }

    @Override public boolean configuredFor(KeycloakSession session, RealmModel realm, UserModel user) { return true; }

    @Override public void setRequiredActions(KeycloakSession session, RealmModel realm, UserModel user) {}

    @Override public void close() {}
}
