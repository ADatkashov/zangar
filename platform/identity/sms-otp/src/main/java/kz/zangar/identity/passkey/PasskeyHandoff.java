package kz.zangar.identity.passkey;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.util.Base64;
import java.util.Map;
import java.util.regex.Pattern;
import kz.zangar.identity.otp.AtomicStore;

/**
 * One-time ticket that carries a fresh native sign-in into the system browser, so a passkey can be registered there without a
 * second SMS. It is bound to the user, the client, the app's session and the PKCE challenge of the browser request, lives for
 * {@link #TTL_SECONDS} and is consumed atomically. Only its hash is stored.
 */
final class PasskeyHandoff {
    static final int TTL_SECONDS = 60;
    /** A passkey may only be added this soon after the user really proved who they are (same window as Keycloak's own actions). */
    static final int MAX_AUTH_AGE_SECONDS = 300;
    static final Pattern CHALLENGE = Pattern.compile("[A-Za-z0-9_-]{43}");
    private static final Pattern TICKET = Pattern.compile("[A-Za-z0-9_-]{43}");
    private static final SecureRandom RANDOM = new SecureRandom();

    record Ticket(String userId, String clientId, String codeChallenge, String sessionId) {}

    private final AtomicStore store;

    PasskeyHandoff(AtomicStore store) { this.store = store; }

    String create(Ticket t) {
        byte[] raw = new byte[32];
        RANDOM.nextBytes(raw);
        String ticket = Base64.getUrlEncoder().withoutPadding().encodeToString(raw);
        store.put(key(ticket), TTL_SECONDS, Map.of("u", t.userId(), "c", t.clientId(), "p", t.codeChallenge(), "s", t.sessionId()));
        return ticket;
    }

    /** The ticket's content, at most once: a second call (replay) gets null, as does anything malformed or expired. */
    Ticket consume(String ticket) {
        if (ticket == null || !TICKET.matcher(ticket).matches()) return null;
        Map<String, String> v = store.take(key(ticket));
        return v == null ? null : new Ticket(v.get("u"), v.get("c"), v.get("p"), v.get("s"));
    }

    static boolean fresh(long authTimeSeconds, long nowSeconds) {
        return authTimeSeconds > 0 && nowSeconds - authTimeSeconds <= MAX_AUTH_AGE_SECONDS;
    }

    private static String key(String ticket) {
        try {
            byte[] h = MessageDigest.getInstance("SHA-256").digest(ticket.getBytes(StandardCharsets.UTF_8));
            return "zangar-passkey-handoff:" + Base64.getUrlEncoder().withoutPadding().encodeToString(h);
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }
}
