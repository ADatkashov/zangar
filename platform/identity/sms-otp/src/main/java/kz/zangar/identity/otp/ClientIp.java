package kz.zangar.identity.otp;

import java.util.function.Function;
import java.util.regex.Pattern;
import org.keycloak.events.EventBuilder;
import org.keycloak.models.KeycloakSession;

/**
 * The address the per-IP send limit counts. Behind a proxy Keycloak takes the first X-Forwarded-For entry, which the client
 * writes itself, so the limit reads a header that only the edge can set: ZANGAR_CLIENT_IP_HEADER, or CF-Connecting-IP on
 * Render (its services sit behind Cloudflare, which refuses a request that brings its own). Elsewhere: the connection address.
 */
final class ClientIp {
    private static final String HEADER = header(System::getenv);
    private static final Pattern ADDRESS = Pattern.compile("[0-9A-Fa-f:.]{2,45}");

    private ClientIp() {}

    /** Events keep the same address: Keycloak itself would record the entry a client can write. */
    static EventBuilder stamp(EventBuilder event, KeycloakSession session) {
        return event.ipAddress(of(session));
    }

    static String of(KeycloakSession session) {
        String value = HEADER == null ? null : session.getContext().getRequestHeaders().getHeaderString(HEADER);
        return pick(value, session.getContext().getConnection().getRemoteAddr());
    }

    static String header(Function<String, String> getenv) {
        String configured = getenv.apply("ZANGAR_CLIENT_IP_HEADER");
        if (configured != null && !configured.isBlank()) return configured.strip();
        return "true".equals(getenv.apply("RENDER")) ? "CF-Connecting-IP" : null;
    }

    /** Anything that is not one address (absent, a list, free text) counts against the connection address instead. */
    static String pick(String headerValue, String remoteAddr) {
        String value = headerValue == null ? "" : headerValue.strip();
        return ADDRESS.matcher(value).matches() ? value : remoteAddr;
    }
}
