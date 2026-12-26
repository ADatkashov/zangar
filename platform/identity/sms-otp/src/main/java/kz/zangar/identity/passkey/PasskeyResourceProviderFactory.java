package kz.zangar.identity.passkey;

import jakarta.ws.rs.Consumes;
import jakarta.ws.rs.DELETE;
import jakarta.ws.rs.GET;
import jakarta.ws.rs.NotFoundException;
import jakarta.ws.rs.POST;
import jakarta.ws.rs.Path;
import jakarta.ws.rs.PathParam;
import jakarta.ws.rs.Produces;
import jakarta.ws.rs.core.MediaType;
import jakarta.ws.rs.core.Response;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import kz.zangar.identity.otp.KeycloakStore;
import org.keycloak.Config;
import org.keycloak.common.util.Time;
import org.keycloak.credential.CredentialModel;
import org.keycloak.events.Details;
import org.keycloak.events.EventBuilder;
import org.keycloak.events.EventType;
import org.keycloak.models.ClientModel;
import org.keycloak.models.ImpersonationSessionNote;
import org.keycloak.models.KeycloakSession;
import org.keycloak.models.KeycloakSessionFactory;
import org.keycloak.models.UserSessionModel;
import org.keycloak.models.credential.WebAuthnCredentialModel;
import org.keycloak.services.managers.AppAuthManager;
import org.keycloak.services.managers.AuthenticationManager;
import org.keycloak.services.resource.RealmResourceProvider;
import org.keycloak.services.resource.RealmResourceProviderFactory;

/**
 * The signed-in user's own passkeys, for the apps:
 *   GET    /realms/{realm}/zangar-passkeys/credentials
 *   DELETE /realms/{realm}/zangar-passkeys/credentials/{id}
 *   POST   /realms/{realm}/zangar-passkeys/handoff  {code_challenge}
 * DELETE and handoff also need a sign-in (passkey or SMS) no older than five minutes, else 409 reauth_required.
 * Every call needs the user's own access token, issued to a client with the attribute zangar.passkey=true (Control has none
 * and answers 404: operators keep password + TOTP). The user is always the token's subject, never request input. Metadata
 * only: no public key or other credential data leaves the server.
 */
public class PasskeyResourceProviderFactory implements RealmResourceProviderFactory {
    public static final String CLIENT_ATTRIBUTE = "zangar.passkey";

    @Override public String getId() { return "zangar-passkeys"; }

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
        private final KeycloakSession session;

        Resource(KeycloakSession session) { this.session = session; }

        @GET @Path("credentials") @Produces(MediaType.APPLICATION_JSON)
        public Response list() {
            var auth = authenticate();
            if (auth == null) return err(401, "invalid_token");
            List<Map<String, Object>> out = auth.user().credentialManager()
                    .getStoredCredentialsByTypeStream(WebAuthnCredentialModel.TYPE_PASSWORDLESS)
                    .map(Resource::view).toList();
            return ok(out);
        }

        @DELETE @Path("credentials/{id}")
        public Response delete(@PathParam("id") String id) {
            var auth = authenticate();
            if (auth == null) return err(401, "invalid_token");
            if (!freshlyAuthenticated(auth.session())) return err(409, "reauth_required");
            CredentialModel c = auth.user().credentialManager().getStoredCredentialById(id);
            // Only the caller's own passkeys: any other credential type or id is simply "not found".
            if (c == null || !WebAuthnCredentialModel.TYPE_PASSWORDLESS.equals(c.getType())) return err(404, "not_found");
            if (!auth.user().credentialManager().removeStoredCredentialById(id)) return err(404, "not_found");
            event(auth, EventType.REMOVE_CREDENTIAL)
                    .detail(Details.CREDENTIAL_TYPE, WebAuthnCredentialModel.TYPE_PASSWORDLESS)
                    .detail(Details.CREDENTIAL_ID, id)
                    .success();
            return Response.noContent().header("Cache-Control", "no-store").build();
        }

        @POST @Path("handoff") @Consumes(MediaType.APPLICATION_JSON) @Produces(MediaType.APPLICATION_JSON)
        public Response handoff(Map<String, String> in) {
            var auth = authenticate();
            if (auth == null) return err(401, "invalid_token");
            String challenge = in == null ? null : in.get("code_challenge");
            if (challenge == null || !PasskeyHandoff.CHALLENGE.matcher(challenge).matches()) return err(400, "invalid_request");
            var us = auth.session();
            if (!freshlyAuthenticated(us)) return err(409, "reauth_required");
            String ticket = new PasskeyHandoff(new KeycloakStore(session.singleUseObjects())).create(
                    new PasskeyHandoff.Ticket(auth.user().getId(), auth.client().getClientId(), challenge, us.getId()));
            event(auth, EventType.CUSTOM_REQUIRED_ACTION).detail("zangar_audit", "passkey_handoff").success();
            return ok(Map.of("ticket", ticket, "expires_in", PasskeyHandoff.TTL_SECONDS));
        }

        /**
         * The user really proved who they are a few minutes ago, in this very session. A refreshed token does not move the
         * time; a handoff or impersonation session never counts.
         */
        private static boolean freshlyAuthenticated(UserSessionModel us) {
            if (us.getNote(PasskeyEntryAuthenticator.HANDOFF_SESSION_NOTE) != null
                    || us.getNote(ImpersonationSessionNote.IMPERSONATOR_ID.toString()) != null) {
                return false;
            }
            String note = us.getNote(AuthenticationManager.AUTH_TIME);
            long authTime = note == null ? us.getStarted() : Long.parseLong(note);
            return PasskeyHandoff.fresh(authTime, Time.currentTime());
        }

        private AuthenticationManager.AuthResult authenticate() {
            var auth = new AppAuthManager.BearerTokenAuthenticator(session).authenticate();
            if (auth == null || auth.user() == null || auth.session() == null || !auth.user().isEnabled()) return null;
            ClientModel client = auth.client();
            if (client == null || !"true".equals(client.getAttribute(CLIENT_ATTRIBUTE))) throw new NotFoundException();
            return auth;
        }

        private EventBuilder event(AuthenticationManager.AuthResult auth, EventType type) {
            return new EventBuilder(session.getContext().getRealm(), session, session.getContext().getConnection())
                    .event(type).client(auth.client()).user(auth.user()).session(auth.session());
        }

        private static Map<String, Object> view(CredentialModel c) {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("id", c.getId());
            m.put("label", c.getUserLabel());
            m.put("created_at", c.getCreatedDate());
            return m;
        }

        private static Response ok(Object body) {
            return Response.ok(body).header("Cache-Control", "no-store").header("Pragma", "no-cache").build();
        }

        private static Response err(int status, String code) {
            return Response.status(status).entity(Map.of("error", code)).header("Cache-Control", "no-store").build();
        }
    }
}
