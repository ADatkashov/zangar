package kz.zangar.identity.otp;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.time.Clock;
import java.util.Base64;
import java.util.HashMap;
import java.util.Map;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;

/**
 * One-time code lifecycle on top of an {@link AtomicStore}. Properties (each covered by a unit test):
 * codes come from SecureRandom and are stored only as salted HMAC (keyed by a secret pepper); a code is consumed by an atomic
 * take so concurrent verifiers cannot both succeed; a wrong guess re-stores the record with a higher attempt count and the code
 * dies at the limit; a new code replaces the previous one; resend cooldown and per-phone / per-IP hourly send limits are enforced
 * with atomic putIfAbsent slots; store keys contain only HMAC identifiers, never the phone number.
 */
public final class OtpService {
    /** Failed code checks one number may cost per hour, however many codes are sent to it. Successful checks do not count. */
    static final int MAX_FAILED_CHECKS_PER_PHONE_PER_HOUR = 25;

    public enum SendResult { SENT, COOLDOWN, RATE_LIMITED, DELIVERY_FAILED }
    public enum VerifyResult { OK, INVALID, EXPIRED_OR_MISSING, TOO_MANY_ATTEMPTS }

    /** Keyed identifier of phone numbers and IPs; HMAC with the pepper so the store never holds raw identifiers. */
    public static final class Hasher {
        private final byte[] pepper;
        public Hasher(byte[] pepper) {
            if (pepper == null || pepper.length < 16) throw new IllegalArgumentException("pepper must be at least 16 bytes");
            this.pepper = pepper.clone();
        }
        public String id(String value) { return b64(mac("id|" + value)); }
        byte[] mac(String data) {
            try {
                Mac m = Mac.getInstance("HmacSHA256");
                m.init(new SecretKeySpec(pepper, "HmacSHA256"));
                return m.doFinal(data.getBytes(StandardCharsets.UTF_8));
            } catch (Exception e) {
                throw new IllegalStateException(e);
            }
        }
    }

    private final AtomicStore store;
    private final SmsProvider sms;
    private final Hasher hasher;
    private final SecureRandom random = new SecureRandom();
    private final Clock clock;
    private final TestNumbers testNumbers;
    private final String env;

    public OtpService(AtomicStore store, SmsProvider sms, Hasher hasher, Clock clock) {
        this(store, sms, hasher, clock, TestNumbers.none());
    }

    public OtpService(AtomicStore store, SmsProvider sms, Hasher hasher, Clock clock, TestNumbers testNumbers) {
        this(store, sms, hasher, clock, testNumbers, "prod");
    }

    /** @param env ZANGAR_ENV; only dev and local honour a temporary send-limit elevation. */
    public OtpService(AtomicStore store, SmsProvider sms, Hasher hasher, Clock clock, TestNumbers testNumbers, String env) {
        this.env = env;
        this.store = store;
        this.sms = sms;
        this.hasher = hasher;
        this.clock = clock;
        this.testNumbers = testNumbers;
    }

    /**
     * @param deliver false creates a decoy record (never sent): used when an unknown number must not receive SMS (flows without
     *                self-registration) while the response stays indistinguishable.
     * @param language language of the SMS text
     */
    public SendResult issue(String phone, String ip, OtpConfig cfg, boolean deliver, OtpMessages.Language language) {
        SendResult r = issue0(phone, ip, cfg, deliver, language);
        OtpMetrics.request(r);
        return r;
    }

    private SendResult issue0(String phone, String ip, OtpConfig cfg, boolean deliver, OtpMessages.Language language) {
        String id = hasher.id(phone);
        if (cfg.resendCooldownSeconds() > 0 && !store.putIfAbsent("otp-cd:" + id, cfg.resendCooldownSeconds())) return SendResult.COOLDOWN;
        // The caller's own address budget comes first: a refused caller must not use up this number's cooldown or hourly quota.
        if (!slot("ip", hasher.id(ip == null ? "unknown" : ip), cfg.sendsPerIpPerHour())) {
            store.take("otp-cd:" + id);
            return SendResult.RATE_LIMITED;
        }
        if (!slot("phone", id, cfg.phoneSendLimit(phone, env, clock.millis()))) return SendResult.RATE_LIMITED;
        String fixed = testNumbers.codeFor(phone, cfg.length());   // synthetic non-production numbers only (see TestNumbers)
        String code = fixed != null ? fixed : digits(cfg.length());
        byte[] salt = new byte[16];
        random.nextBytes(salt);
        String saltB64 = b64(salt);
        Map<String, String> rec = new HashMap<>();
        rec.put("h", digest(id, saltB64, deliver ? code : digits(cfg.length()) + "decoy"));
        rec.put("s", saltB64);
        rec.put("a", "0");
        rec.put("exp", Long.toString(clock.millis() + cfg.ttlSeconds() * 1000L));
        store.put("otp:" + id, cfg.ttlSeconds(), rec);   // replaces (invalidates) any previous code
        if (!deliver) return SendResult.SENT;
        try {
            sms.send(phone, OtpMessages.code(language, code));
            return SendResult.SENT;
        } catch (SmsProvider.SmsException e) {
            store.take("otp:" + id);
            return SendResult.DELIVERY_FAILED;
        }
    }

    public VerifyResult verify(String phone, String candidate, OtpConfig cfg) {
        VerifyResult r = verify0(phone, candidate, cfg);
        OtpMetrics.verification(r);
        return r;
    }

    private VerifyResult verify0(String phone, String candidate, OtpConfig cfg) {
        String id = hasher.id(phone);
        Map<String, String> taken = store.take("otp:" + id);   // atomic: one verifier at a time sees the record
        if (taken == null) return VerifyResult.EXPIRED_OR_MISSING;
        Map<String, String> rec = new HashMap<>(taken);       // never mutate what a store hands out (Keycloak's maps are immutable)
        long exp = Long.parseLong(rec.get("exp"));
        if (clock.millis() >= exp) return VerifyResult.EXPIRED_OR_MISSING;
        String failure = reserveFailedCheck(id);
        if (failure == null) return VerifyResult.TOO_MANY_ATTEMPTS;   // the number's hourly budget is spent: the code is dead
        String given = candidate == null ? "" : candidate.strip();
        boolean shapeOk = given.matches("[0-9]{" + cfg.length() + "}");
        boolean match = MessageDigest.isEqual(digest(id, rec.get("s"), shapeOk ? given : "x").getBytes(StandardCharsets.UTF_8),
                rec.get("h").getBytes(StandardCharsets.UTF_8));
        if (match && shapeOk) {
            store.take(failure);                           // not a failure: give the slot back
            return VerifyResult.OK;                        // record stays removed: single use
        }
        int attempts = Integer.parseInt(rec.get("a")) + 1;
        if (attempts >= cfg.maxAttempts()) return VerifyResult.TOO_MANY_ATTEMPTS;   // code is dead
        rec.put("a", Integer.toString(attempts));
        long remaining = Math.max(1, (exp - clock.millis()) / 1000);
        // A newer code issued in the meantime must not be overwritten by this stale record.
        if (!store.contains("otp:" + id)) store.put("otp:" + id, remaining, rec);
        return VerifyResult.INVALID;
    }

    public SmsProvider provider() { return sms; }

    /** The key of the slot taken for this check, or null when none is left. Taken before comparing, so parallel guesses count. */
    private String reserveFailedCheck(String id) {
        for (int i = 0; i < MAX_FAILED_CHECKS_PER_PHONE_PER_HOUR; i++) {
            String key = "otp-fail:" + id + ":" + i;
            if (store.putIfAbsent(key, 3600)) return key;
        }
        return null;
    }

    private boolean slot(String scope, String id, int limit) {
        for (int i = 0; i < limit; i++) {
            if (store.putIfAbsent("otp-rl:" + scope + ":" + id + ":" + i, 3600)) return true;
        }
        return false;
    }

    private String digits(int n) {
        StringBuilder sb = new StringBuilder(n);
        for (int i = 0; i < n; i++) sb.append(random.nextInt(10));
        return sb.toString();
    }

    private String digest(String id, String salt, String code) {
        return b64(hasher.mac("otp|" + id + "|" + salt + "|" + code));
    }

    private static String b64(byte[] b) { return Base64.getUrlEncoder().withoutPadding().encodeToString(b); }
}
