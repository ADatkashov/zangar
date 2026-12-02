package kz.zangar.identity.guard;

import static org.junit.jupiter.api.Assertions.*;
import java.util.Map;
import org.junit.jupiter.api.Test;

class AdminGuardPolicyTest {
    static final String S = "0123456789abcdef0123456789abcdef-secret";

    static AdminGuardPolicy p(Map<String, String> env) { return AdminGuardPolicy.fromEnv(env::get); }

    @Test void adminPlaneIsDeniedWithoutOrWithWrongSecretAndAllowedWithTheRightOne() {
        var g = p(Map.of("ZANGAR_ENV", "dev", "ZANGAR_ADMIN_EDGE_SECRET", S));
        for (String path : new String[]{"/admin/realms", "/admin/master/console/", "/realms/master", "/realms/master/protocol/openid-connect/auth", "/metrics", "/q/health"}) {
            assertFalse(g.allows(path, null), path);
            assertFalse(g.allows(path, "wrong"), path);
            assertFalse(g.allows(path, S + "x"), path);
            assertTrue(g.allows(path, S), path);
        }
    }

    @Test void publicOidcAndApplicationRealmStayOpen() {
        var g = p(Map.of("ZANGAR_ENV", "dev", "ZANGAR_ADMIN_EDGE_SECRET", S));
        for (String path : new String[]{"/realms/zangar-dev/.well-known/openid-configuration", "/realms/zangar-dev/protocol/openid-connect/certs",
                "/realms/zangar-dev/protocol/openid-connect/token", "/realms/zangar-dev/login-actions/authenticate", "/resources/abc/login/zangar/css/zangar.css", "/health/ready", "/"}) {
            assertTrue(g.allows(path, null), path);
        }
    }

    @Test void pathTricksDoNotBypassTheGuard() {
        var g = p(Map.of("ZANGAR_ENV", "dev", "ZANGAR_ADMIN_EDGE_SECRET", S));
        for (String path : new String[]{"//admin/realms", "/./admin/realms", "/ADMIN/realms", "/realms/zangar-dev/../master/x", "/admin", "/realms/MASTER", "\\admin\\realms", "/a/../admin/serverinfo"}) {
            assertFalse(g.allows(path, null), path);
        }
        assertFalse(AdminGuardPolicy.isProtected("/realms/master-not"), "a realm that merely starts with 'master' is a different realm");
    }

    @Test void failsClosedWithoutAValidSecretOutsideLocal() {
        for (Map<String, String> env : new Map[]{Map.of("ZANGAR_ENV", "dev"), Map.of(), Map.of("ZANGAR_ENV", "prod", "ZANGAR_ADMIN_EDGE_SECRET", "short"),
                Map.of("ZANGAR_ENV", "dev", "ZANGAR_ADMIN_EDGE_SECRET", "unset-run-identity-render-secrets-is-long-enough")}) {
            var g = p(env);
            assertFalse(g.allows("/admin/realms", "anything"), env.toString());
            assertTrue(g.allows("/realms/zangar-dev/.well-known/openid-configuration", null));
        }
    }

    @Test void guardCannotBeSwitchedOffOutsideLocal() {
        assertFalse(p(Map.of("ZANGAR_ENV", "dev", "ZANGAR_ADMIN_GUARD", "off")).allows("/admin/realms", null));
        assertFalse(p(Map.of("ZANGAR_ADMIN_GUARD", "off")).allows("/admin/realms", null));
    }

    @Test void localKeepsDeveloperBehaviourUnlessExplicitlyEnabled() {
        assertTrue(p(Map.of("ZANGAR_ENV", "local")).allows("/admin/realms", null));
        assertFalse(p(Map.of("ZANGAR_ENV", "local", "ZANGAR_ADMIN_GUARD", "on", "ZANGAR_ADMIN_EDGE_SECRET", S)).allows("/admin/realms", null));
        assertTrue(p(Map.of("ZANGAR_ENV", "local", "ZANGAR_ADMIN_GUARD", "on", "ZANGAR_ADMIN_EDGE_SECRET", S)).allows("/admin/realms", S));
    }
}
