package kz.zangar.identity.otp;

import jakarta.ws.rs.GET;
import jakarta.ws.rs.NotFoundException;
import jakarta.ws.rs.Path;
import jakarta.ws.rs.Produces;
import jakarta.ws.rs.QueryParam;
import jakarta.ws.rs.core.MediaType;
import jakarta.ws.rs.NotAuthorizedException;
import jakarta.ws.rs.ForbiddenException;
import java.util.Map;
import org.keycloak.Config;
import org.keycloak.models.KeycloakSession;
import org.keycloak.models.KeycloakSessionFactory;
import org.keycloak.models.RoleModel;
import org.keycloak.services.managers.AppAuthManager;
import org.keycloak.services.managers.AuthenticationManager;
import org.keycloak.services.resource.RealmResourceProvider;
import org.keycloak.services.resource.RealmResourceProviderFactory;

/**
 * Test-only read access to the last fake SMS: GET /realms/{realm}/zangar-test-sms/last?phone=+7... It answers 404 unless
 * ZANGAR_ENV is local/dev/test AND the fake provider is selected (checked per request: EnvironmentDependentProviderFactory is
 * evaluated at BUILD time, when the runtime environment is unknown), and every call needs a master-realm admin bearer token. It is the single place a test OTP can be read; nothing is logged and no metric carries it.
 */
public class TestSmsResourceProviderFactory implements RealmResourceProviderFactory {
    @Override public String getId() { return "zangar-test-sms"; }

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

        @GET @Path("last") @Produces(MediaType.APPLICATION_JSON)
        public Map<String, String> last(@QueryParam("phone") String phone) {
            if (!Settings.get().fakeAllowed()) throw new NotFoundException();
            var master = session.realms().getRealmByName("master");
            // Like Keycloak's own admin endpoints: verify the token in the context of the realm that issued it (master).
            var original = session.getContext().getRealm();
            AuthenticationManager.AuthResult auth;
            try {
                session.getContext().setRealm(master);
                auth = new AppAuthManager.BearerTokenAuthenticator(session).setRealm(master)
                        .setConnection(session.getContext().getConnection()).setHeaders(session.getContext().getRequestHeaders()).authenticate();
            } finally {
                session.getContext().setRealm(original);
            }
            if (auth == null) {
                org.jboss.logging.Logger.getLogger(Resource.class).warnf("test-sms auth failed; authorization header present=%s", session.getContext().getRequestHeaders().getHeaderString("Authorization") != null);
                throw new NotAuthorizedException("Bearer");
            }
            RoleModel admin = master.getRole("admin");
            if (admin == null || !auth.user().hasRole(admin)) throw new ForbiddenException();
            String e164 = PhoneNumbers.normalize(phone, "7");
            Map<String, String> m = e164 == null ? null : new FakeSmsProvider(new KeycloakStore(session.singleUseObjects()), Settings.get().hasher).last(e164);
            if (m == null) throw new NotFoundException();
            return Map.of("text", m.get("text"));
        }
    }
}
