package kz.zangar.identity.guard;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.Locale;
import java.util.function.Function;

/**
 * Decides whether a request may reach the Keycloak administration plane (Admin Console, Admin REST API, master realm).
 * Why inside Keycloak: `hostname-admin` does not restrict access and Render has no inbound allow-list, so the direct *.onrender.com
 * URL would bypass any edge product. The admin plane is therefore reachable only with a shared secret header that the owner (and the
 * CI admin workflow) holds. Fail closed: outside LOCAL the guard is always on, and with no valid secret configured it denies everything.
 */
public final class AdminGuardPolicy {
    public static final String HEADER = "X-Zangar-Edge-Secret";
    private final boolean enforce;
    private final byte[] secret;   // null when not configured

    AdminGuardPolicy(boolean enforce, String secret) {
        this.enforce = enforce;
        this.secret = secret != null && secret.length() >= 32 && !secret.startsWith("unset-") ? secret.getBytes(StandardCharsets.UTF_8) : null;
    }

    /**
     * The guard is enforced in every environment except LOCAL, where it stays off (developer/CI stacks) unless ZANGAR_ADMIN_GUARD=on.
     * An unset or unknown ZANGAR_ENV enforces it, and no setting can switch it off outside LOCAL.
     */
    public static AdminGuardPolicy fromEnv(Function<String, String> env) {
        String e = env.apply("ZANGAR_ENV");
        boolean local = e != null && e.strip().equalsIgnoreCase("local");
        String mode = env.apply("ZANGAR_ADMIN_GUARD");
        boolean explicitOn = mode != null && mode.strip().equalsIgnoreCase("on");
        return new AdminGuardPolicy(!local || explicitOn, env.apply("ZANGAR_ADMIN_EDGE_SECRET"));
    }

    /** Paths that belong to the administration plane, after decoding and normalisation (//, /./, case of the first segment). */
    public static boolean isProtected(String rawPath) {
        if (rawPath == null) return true;
        String p = rawPath.replace('\\', '/');
        StringBuilder out = new StringBuilder();
        for (String seg : p.split("/")) {
            if (seg.isEmpty() || seg.equals(".")) continue;
            if (seg.equals("..")) { int i = out.lastIndexOf("/"); out.setLength(Math.max(i, 0)); continue; }
            out.append('/').append(seg);
        }
        String n = out.toString().toLowerCase(Locale.ROOT);
        if (n.isEmpty()) return false;
        return n.equals("/admin") || n.startsWith("/admin/")
                || n.equals("/realms/master") || n.startsWith("/realms/master/")
                || n.startsWith("/metrics") || n.startsWith("/q/");
    }

    public boolean allows(String path, String presentedSecret) {
        if (!enforce || !isProtected(path)) return true;
        if (secret == null || presentedSecret == null) return false;
        return MessageDigest.isEqual(secret, presentedSecret.getBytes(StandardCharsets.UTF_8));
    }
}
