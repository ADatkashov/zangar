package kz.zangar.identity.otp;

import jakarta.ws.rs.DELETE;
import jakarta.ws.rs.GET;
import jakarta.ws.rs.NotFoundException;
import jakarta.ws.rs.POST;
import jakarta.ws.rs.Path;
import jakarta.ws.rs.PathParam;
import jakarta.ws.rs.Produces;
import jakarta.ws.rs.core.MediaType;
import jakarta.ws.rs.core.Response;
import java.time.Instant;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import org.jboss.logging.Logger;
import org.keycloak.Config;
import org.keycloak.common.util.Time;
import org.keycloak.models.ClientModel;
import org.keycloak.models.KeycloakSession;
import org.keycloak.models.KeycloakSessionFactory;
import org.keycloak.models.RealmModel;
import org.keycloak.models.UserModel;
import org.keycloak.models.UserSessionModel;
import org.keycloak.models.UserSessionProvider;
import org.keycloak.representations.AccessToken;
import org.keycloak.services.resource.RealmResourceProvider;
import org.keycloak.services.resource.RealmResourceProviderFactory;

/**
 * User-scoped account security for the mobile apps (lane D Phase 1, design note in the client matrix):
 *   GET    /realms/{realm}/zangar-account/sessions            own sessions (current flagged)
 *   DELETE /realms/{realm}/zangar-account/sessions/{sid}      end one of MY sessions
 *   POST   /realms/{realm}/zangar-account/sessions/revoke-others   end all but the current one (step-up)
 *   GET    /realms/{realm}/zangar-account/passkeys            own WebAuthn credential metadata
 *
 * Auth: the caller's own Bearer access token (the four app clients only), validated locally against the
 * realm keys; the user and session come from the token only — never from a path/body id. Another user's
 * session is indistinguishable from a missing one (404). Identity data stays in Keycloak (ADR-007):
 * Home Services is not involved. No tokens, codes or personal data are logged (action + counts only).
 */
public class AccountResourceProviderFactory implements RealmResourceProviderFactory {
    @Override public String getId() { return "zangar-account"; }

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
        private static final Set<String> CLIENTS = Set.of("zangar-client", "zangar-business", "zangar-pro", "zangar-control");
        private static final int STEP_UP_MAX_AGE_SECONDS = 300;

        private final KeycloakSession session;

        Resource(KeycloakSession session) { this.session = session; }

        private record Caller(UserModel user, AccessToken token, String sessionId) {}

        private static Response err(int status, String error) {
            return Response.status(status).type(MediaType.APPLICATION_JSON)
                    .entity("{\"error\":\"" + error + "\"}").build();
        }

        private static Response ok(Object body) {
            return Response.ok(body, MediaType.APPLICATION_JSON).build();
        }

        /** The authenticated caller from the Bearer token, or a 401 response via exception-free null. */
        private Caller caller() {
            String header = session.getContext().getRequestHeaders() == null ? null
                    : session.getContext().getRequestHeaders().getHeaderString("Authorization");
            if (header == null || !header.startsWith("Bearer ")) return null;
            AccessToken token;
            try {
                token = new org.keycloak.jose.jws.DefaultTokenManager(session).decode(header.substring(7).trim(), AccessToken.class);
            } catch (Exception e) {
                return null;
            }
            RealmModel realm = session.getContext().getRealm();
            if (token == null || realm == null) return null;
            if (!token.isActive()) return null;
            String issuer = token.getIssuer();
            if (issuer == null || !issuer.endsWith("/realms/" + realm.getName())) return null;
            if (!token.hasAnyAudience(List.of("zangar-api", "zangar-control-api"))) return null;
            if (!CLIENTS.contains(token.getIssuedFor())) return null;
            if (token.getSubject() == null || token.getSessionId() == null) return null;
            UserModel user = session.users().getUserById(realm, token.getSubject());
            if (user == null || !user.isEnabled()) return null;
            if (!org.keycloak.protocol.oidc.TokenManager.isUserValid(session, realm, token, user)) return null;
            UserSessionModel current = session.getProvider(UserSessionProvider.class).getUserSession(realm, token.getSessionId());
            if (current == null || !user.getId().equals(current.getUser().getId())) return null;
            return new Caller(user, token, token.getSessionId());
        }

        private UserSessionProvider sessions() {
            return session.getProvider(UserSessionProvider.class);
        }

        private Map<String, Object> sessionView(RealmModel realm, UserSessionModel s, String currentSid) {
            List<String> clients = new ArrayList<>();
            for (Map.Entry<String, org.keycloak.models.AuthenticatedClientSessionModel> e : s.getAuthenticatedClientSessions().entrySet()) {
                ClientModel c = realm.getClientById(e.getKey());
                clients.add(c != null ? c.getClientId() : e.getKey());
            }
            Map<String, Object> out = new LinkedHashMap<>();
            out.put("id", s.getId());
            out.put("clients", clients);
            out.put("startedAt", Instant.ofEpochSecond(s.getStarted()).toString());
            out.put("lastAccessAt", Instant.ofEpochSecond(s.getLastSessionRefresh()).toString());
            out.put("ipAddress", s.getIpAddress());
            out.put("authMethod", s.getAuthMethod());
            out.put("rememberMe", s.isRememberMe());
            out.put("current", s.getId().equals(currentSid));
            return out;
        }

        @GET @Path("sessions") @Produces(MediaType.APPLICATION_JSON)
        public Response listSessions() {
            Caller caller = caller();
            if (caller == null) return err(401, "invalid_token");
            RealmModel realm = session.getContext().getRealm();
            List<Object> out = sessions().getUserSessionsStream(realm, caller.user())
                    .map(s -> (Object) sessionView(realm, s, caller.sessionId())).toList();
            return ok(out);
        }

        @DELETE @Path("sessions/{sid}") @Produces(MediaType.APPLICATION_JSON)
        public Response deleteSession(@PathParam("sid") String sid) {
            Caller caller = caller();
            if (caller == null) return err(401, "invalid_token");
            RealmModel realm = session.getContext().getRealm();
            UserSessionModel victim = sid == null ? null : sessions().getUserSession(realm, sid);
            if (victim == null || !caller.user().getId().equals(victim.getUser().getId())) {
                return err(404, "session_not_found");
            }
            sessions().removeUserSession(realm, victim);
            LOG.info("account session ended by owner");
            return Response.noContent().build();
        }

        @POST @Path("sessions/revoke-others") @Produces(MediaType.APPLICATION_JSON)
        public Response revokeOthers() {
            Caller caller = caller();
            if (caller == null) return err(401, "invalid_token");
            // Step-up: the original authentication (auth_time) must be fresh; a long-lived refresh chain is not enough.
            Long authTime = caller.token().getAuth_time();
            if (authTime == null || Time.currentTime() - authTime > STEP_UP_MAX_AGE_SECONDS) {
                return err(403, "step_up_required");
            }
            RealmModel realm = session.getContext().getRealm();
            List<UserSessionModel> mine = sessions().getUserSessionsStream(realm, caller.user()).toList();
            int removed = 0;
            for (UserSessionModel s : mine) {
                if (!s.getId().equals(caller.sessionId())) {
                    sessions().removeUserSession(realm, s);
                    removed++;
                }
            }
            LOG.info("account sessions revoked-others: " + removed);
            Map<String, Object> out = new LinkedHashMap<>();
            out.put("revoked", removed);
            return ok(out);
        }

        @GET @Path("passkeys") @Produces(MediaType.APPLICATION_JSON)
        public Response listPasskeys() {
            Caller caller = caller();
            if (caller == null) return err(401, "invalid_token");
            List<Object> out = caller.user().credentialManager().getStoredCredentialsStream()
                    .filter(c -> c.getType() != null && c.getType().startsWith("webauthn"))
                    .map(c -> {
                        Map<String, Object> m = new LinkedHashMap<>();
                        m.put("id", c.getId());
                        m.put("type", c.getType());
                        m.put("label", c.getUserLabel());
                        m.put("createdAt", c.getCreatedDate() == null ? null : Instant.ofEpochMilli(c.getCreatedDate()).toString());
                        return (Object) m;
                    }).toList();
            return ok(out);
        }
    }
}
