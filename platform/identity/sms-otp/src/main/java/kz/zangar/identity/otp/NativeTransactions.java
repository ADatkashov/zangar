package kz.zangar.identity.otp;

import java.security.SecureRandom;
import java.util.Base64;
import java.util.HashMap;
import java.util.Map;
import java.util.regex.Pattern;

/**
 * Server-side handle (`txn`) of one native sign-in attempt. It binds the phone number, client, redirect URI, PKCE challenge, state and
 * nonce chosen at the REQUEST step, so the VERIFY step can only continue that exact attempt: a code cannot be replayed against another
 * number, client or PKCE challenge. The handle is random (256 bits), stored only as a keyed hash, expires with the code and is
 * removed on success, expiry or when the attempt budget is spent. Wrong guesses keep it (the code's own attempt counter limits them).
 */
public final class NativeTransactions {
    public record Txn(String phone, String clientId, String redirectUri, String codeChallenge, String state, String nonce, String scope) {}

    static final Pattern CHALLENGE = Pattern.compile("[A-Za-z0-9_-]{43}");   // S256 challenge: base64url of 32 bytes
    static final int MAX_FIELD = 256;

    private final AtomicStore store;
    private final OtpService.Hasher hasher;
    private final SecureRandom random = new SecureRandom();

    public NativeTransactions(AtomicStore store, OtpService.Hasher hasher) {
        this.store = store;
        this.hasher = hasher;
    }

    /** @return the opaque handle to give to the app. */
    public String create(Txn t, long ttlSeconds) {
        byte[] raw = new byte[32];
        random.nextBytes(raw);
        String id = Base64.getUrlEncoder().withoutPadding().encodeToString(raw);
        Map<String, String> rec = new HashMap<>();
        rec.put("p", t.phone());
        rec.put("c", t.clientId());
        rec.put("r", t.redirectUri());
        rec.put("ch", t.codeChallenge());
        rec.put("st", nz(t.state()));
        rec.put("no", nz(t.nonce()));
        rec.put("sc", nz(t.scope()));
        store.put(key(id), ttlSeconds, rec);
        return id;
    }

    /** Reads without consuming (wrong guesses must not destroy the attempt). Null when unknown, malformed or expired. */
    public Txn get(String id) {
        if (id == null || id.length() != 43 || !id.matches("[A-Za-z0-9_-]+")) return null;
        Map<String, String> rec = store.get(key(id));
        if (rec == null) return null;
        return new Txn(rec.get("p"), rec.get("c"), rec.get("r"), rec.get("ch"), rec.get("st"), rec.get("no"), rec.get("sc"));
    }

    public void end(String id) {
        if (id != null && id.length() == 43) store.take(key(id));
    }

    private String key(String id) { return "ntx:" + hasher.id("txn|" + id); }

    private static String nz(String s) { return s == null ? "" : s; }

    /** Field length guard for values the app controls and that end up in the authorization session. */
    static boolean boundedOrNull(String s) { return s == null || s.length() <= MAX_FIELD; }
}
