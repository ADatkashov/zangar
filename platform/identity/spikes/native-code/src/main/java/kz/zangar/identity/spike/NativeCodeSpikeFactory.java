package kz.zangar.identity.spike;

import jakarta.ws.rs.Consumes;
import jakarta.ws.rs.ForbiddenException;
import jakarta.ws.rs.NotAuthorizedException;
import jakarta.ws.rs.NotFoundException;
import jakarta.ws.rs.POST;
import jakarta.ws.rs.Path;
import jakarta.ws.rs.Produces;
import jakarta.ws.rs.core.MediaType;
import java.net.URI;
import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Set;
import org.jboss.logging.Logger;
import org.keycloak.Config;
import org.keycloak.authentication.AuthenticationProcessor;
import org.keycloak.common.util.Time;
import org.keycloak.events.EventBuilder;
import org.keycloak.events.EventType;
import org.keycloak.models.ClientModel;
import org.keycloak.models.KeycloakSession;
import org.keycloak.models.KeycloakSessionFactory;
import org.keycloak.models.RealmModel;
import org.keycloak.models.RoleModel;
import org.keycloak.models.UserModel;
import org.keycloak.models.UserSessionModel;
import org.keycloak.protocol.LoginProtocol;
import org.keycloak.protocol.oidc.OIDCLoginProtocol;
import org.keycloak.protocol.oidc.utils.RedirectUtils;
import org.keycloak.services.managers.AppAuthManager;
import org.keycloak.services.managers.AuthenticationManager;
import org.keycloak.services.managers.AuthenticationSessionManager;
import org.keycloak.services.resource.RealmResourceProvider;
import org.keycloak.services.resource.RealmResourceProviderFactory;
import org.keycloak.sessions.AuthenticationSessionModel;
import org.keycloak.sessions.RootAuthenticationSessionModel;

/**
 * SPIKE (throwaway, test image only). POST /realms/{realm}/zangar-native-spike/code
 * Body: client_id, redirect_uri, code_challenge (S256), state, nonce, scope, user_id.
 * It SKIPS the phone proof on purpose: the spike answers only "can we mint a standard authorization code without a browser?".
 * It answers 404 unless ZANGAR_NATIVE_SPIKE=1, needs a master-realm admin bearer token and works only for the clients listed in
 * ZANGAR_NATIVE_SPIKE_CLIENTS (default zangar-client). Never present in the production image.
 */
public class NativeCodeSpikeFactory implements RealmResourceProviderFactory {
    @Override public String getId() { return "zangar-native-spike"; }
    @Override public RealmResourceProvider create(KeycloakSession session) {
        return new RealmResourceProvider() {
            @Override public Object getResource() { return new Resource(session); }
            @Override public void close() {}
        };
    }
    @Override public void init(Config.Scope config) {}
    @Override public void postInit(KeycloakSessionFactory factory) {}
    @Override public void close() {}

    public static class Resource {
        private static final Logger LOG = Logger.getLogger(Resource.class);
        private final KeycloakSession session;
        Resource(KeycloakSession session) { this.session = session; }

        @POST @Path("code") @Consumes(MediaType.APPLICATION_JSON) @Produces(MediaType.APPLICATION_JSON)
        public Map<String, Object> code(Map<String, String> in) {
            if (!"1".equals(System.getenv("ZANGAR_NATIVE_SPIKE"))) throw new NotFoundException();
            requireMasterAdmin();
            RealmModel realm = session.getContext().getRealm();
            String clientId = in.get("client_id");
            Set<String> allowed = Set.of(System.getenv().getOrDefault("ZANGAR_NATIVE_SPIKE_CLIENTS", "zangar-client").split(","));
            ClientModel client = clientId == null ? null : realm.getClientByClientId(clientId);
            if (client == null || !allowed.contains(clientId) || !client.isEnabled() || !client.isPublicClient() || !client.isStandardFlowEnabled()) {
                return err("invalid_client");
            }
            String redirect = in.get("redirect_uri");
            if (redirect == null || RedirectUtils.verifyRedirectUri(session, redirect, client) == null) return err("invalid_redirect_uri");
            String challenge = in.get("code_challenge");
            if (challenge == null || !challenge.matches("[A-Za-z0-9_-]{43}")) return err("invalid_code_challenge");
            UserModel user = in.get("user_id") == null ? null : session.users().getUserById(realm, in.get("user_id"));
            if (user == null) return err("invalid_user");

            // No browser cookie: this authentication session lives only on the server for the duration of this call.
            RootAuthenticationSessionModel root = new AuthenticationSessionManager(session).createAuthenticationSession(realm, false);
            AuthenticationSessionModel as = root.createAuthenticationSession(client);
            as.setProtocol(OIDCLoginProtocol.LOGIN_PROTOCOL);
            as.setRedirectUri(redirect);
            as.setAction(AuthenticationSessionModel.Action.AUTHENTICATE.name());
            as.setClientNote(OIDCLoginProtocol.RESPONSE_TYPE_PARAM, "code");
            as.setClientNote(OIDCLoginProtocol.REDIRECT_URI_PARAM, redirect);
            as.setClientNote(OIDCLoginProtocol.ISSUER, org.keycloak.services.Urls.realmIssuer(session.getContext().getUri().getBaseUri(), realm.getName()));
            as.setClientNote(OIDCLoginProtocol.CODE_CHALLENGE_PARAM, challenge);
            as.setClientNote(OIDCLoginProtocol.CODE_CHALLENGE_METHOD_PARAM, "S256");
            if (in.get("state") != null) as.setClientNote(OIDCLoginProtocol.STATE_PARAM, in.get("state"));
            if (in.get("nonce") != null) as.setClientNote(OIDCLoginProtocol.NONCE_PARAM, in.get("nonce"));
            as.setClientNote(org.keycloak.OAuth2Constants.SCOPE, in.getOrDefault("scope", "openid"));
            as.setAuthenticatedUser(user);
            session.getContext().setClient(client);
            session.getContext().setAuthenticationSession(as);

            EventBuilder event = new EventBuilder(realm, session, session.getContext().getConnection()).event(EventType.LOGIN).client(client)
                    .detail("zangar_native", "spike");
            var connection = session.getContext().getConnection();
            var request = session.getContext().getHttpRequest();
            // Fail closed: any pending required action / consent means the browser flow must run. Checked BEFORE a user session exists.
            String pending = user.isEnabled() ? AuthenticationManager.nextRequiredAction(session, as, request, event) : "disabled";
            if (pending != null) {
                LOG.infof("native spike: no code (%s), the client must use the browser", pending);
                new AuthenticationSessionManager(session).removeAuthenticationSession(realm, as, true);
                return err("use_browser");
            }
            // Same steps as AuthenticationManager.finishedRequiredActions, WITHOUT redirectAfterSuccessfulFlow: that method writes the
            // browser SSO cookies (KEYCLOAK_SESSION / KEYCLOAK_IDENTITY), which a native app must never receive.
            var ctx = AuthenticationProcessor.attachSession(as, null, session, realm, connection, event);
            var userSession = ctx.getClientSession().getUserSession();
            userSession.setState(UserSessionModel.State.LOGGED_IN);
            userSession.setNote(AuthenticationManager.AUTH_TIME, String.valueOf(Time.currentTime()));
            AuthenticationManager.logSuccess(session, as);
            event.event(EventType.LOGIN).session(userSession);
            LoginProtocol protocol = session.getProvider(LoginProtocol.class, as.getProtocol());
            protocol.setRealm(realm).setHttpHeaders(request.getHttpHeaders()).setUriInfo(session.getContext().getUri()).setEventBuilder(event);
            var response = protocol.authenticated(as, userSession, ctx);
            event.success();
            URI location = response != null && response.getStatus() == 302 ? response.getLocation() : null;
            if (location == null || !location.toString().startsWith(redirect)) {
                LOG.warnf("native spike: unexpected response (status=%s)", response == null ? "null" : response.getStatus());
                return err("use_browser");
            }
            Map<String, Object> out = new LinkedHashMap<>();
            for (String kv : location.getRawQuery() == null ? new String[0] : location.getRawQuery().split("&")) {
                int i = kv.indexOf('=');
                if (i > 0) out.put(kv.substring(0, i), URLDecoder.decode(kv.substring(i + 1), StandardCharsets.UTF_8));
            }
            out.keySet().retainAll(Set.of("code", "state", "iss", "session_state"));
            return out;
        }

        private static Map<String, Object> err(String e) {
            return Map.of("error", e);
        }

        private void requireMasterAdmin() {
            var master = session.realms().getRealmByName("master");
            var original = session.getContext().getRealm();
            AuthenticationManager.AuthResult auth;
            try {
                session.getContext().setRealm(master);
                auth = new AppAuthManager.BearerTokenAuthenticator(session).setRealm(master)
                        .setConnection(session.getContext().getConnection()).setHeaders(session.getContext().getRequestHeaders()).authenticate();
            } finally {
                session.getContext().setRealm(original);
            }
            if (auth == null) throw new NotAuthorizedException("Bearer");
            RoleModel admin = master.getRole("admin");
            if (admin == null || !auth.user().hasRole(admin)) throw new ForbiddenException();
        }
    }
}
