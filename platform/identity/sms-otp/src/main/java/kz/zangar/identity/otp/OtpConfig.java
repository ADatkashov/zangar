package kz.zangar.identity.otp;

import java.util.Map;

/**
 * All values are configurable per authentication flow (authenticator config); these are the owner-approved defaults.
 * The per-phone send limit can only be lowered by configuration: {@link #MAX_SENDS_PER_PHONE_PER_HOUR} is a hard ceiling.
 * Above it: synthetic test numbers on DEV (owner decision 2026-12-31) and a temporary elevation, see {@link #phoneSendLimit}.
 */
public record OtpConfig(int length, int ttlSeconds, int resendCooldownSeconds, int maxAttempts,
                        int sendsPerPhonePerHour, int sendsPerIpPerHour, boolean allowRegistration, String defaultCountryCode,
                        int elevatedSendsPerPhonePerHour, long elevatedUntilEpochSeconds) {

    public static final int MAX_SENDS_PER_PHONE_PER_HOUR = 5;
    static final int MAX_ELEVATED_SENDS_PER_PHONE_PER_HOUR = 50;
    /** Standing limit of a synthetic test number on DEV (owner decision 2026-12-31), so screen captures are not held back. */
    static final int DEV_SYNTHETIC_SENDS_PER_PHONE_PER_HOUR = 50;
    /** An elevation that ends further ahead than this is ignored as a whole, so it can never be made permanent. */
    static final long MAX_ELEVATION_SECONDS = 2 * 3600;

    /** A configuration without elevation. */
    public OtpConfig(int length, int ttlSeconds, int resendCooldownSeconds, int maxAttempts,
                     int sendsPerPhonePerHour, int sendsPerIpPerHour, boolean allowRegistration, String defaultCountryCode) {
        this(length, ttlSeconds, resendCooldownSeconds, maxAttempts, sendsPerPhonePerHour, sendsPerIpPerHour, allowRegistration,
                defaultCountryCode, 0, 0);
    }

    public static OtpConfig defaults() {
        return new OtpConfig(6, 120, 60, 5, MAX_SENDS_PER_PHONE_PER_HOUR, 20, true, "7");
    }

    public static OtpConfig from(Map<String, String> c) {
        OtpConfig d = defaults();
        if (c == null) return d;
        return new OtpConfig(
                bounded(c, "otp.length", d.length, 4, 10),
                bounded(c, "otp.ttl", d.ttlSeconds, 30, 900),
                bounded(c, "otp.resend.cooldown", d.resendCooldownSeconds, 0, 3600),
                bounded(c, "otp.max.attempts", d.maxAttempts, 1, 10),
                bounded(c, "otp.rate.phone.hour", d.sendsPerPhonePerHour, 1, MAX_SENDS_PER_PHONE_PER_HOUR),
                bounded(c, "otp.rate.ip.hour", d.sendsPerIpPerHour, 1, 5000),
                Boolean.parseBoolean(c.getOrDefault("otp.allow.registration", String.valueOf(d.allowRegistration))),
                c.getOrDefault("otp.default.country", d.defaultCountryCode),
                bounded(c, "otp.elevated.phone.hour", 0, 0, MAX_ELEVATED_SENDS_PER_PHONE_PER_HOUR),
                epochSeconds(c.get("otp.elevated.until")));
    }

    /**
     * Sends per hour allowed for this number right now. A synthetic number (+7701999xxxx, never a real subscriber) always has
     * {@link #DEV_SYNTHETIC_SENDS_PER_PHONE_PER_HOUR} when the server runs with ZANGAR_ENV dev. The elevated value applies only
     * when ALL of these hold: ZANGAR_ENV dev or local, a synthetic number, and the elevation ends in the future but no further
     * than {@link #MAX_ELEVATION_SECONDS} ahead. Every other case has the base limit.
     */
    int phoneSendLimit(String e164, String env, long nowMillis) {
        boolean synthetic = TestNumbers.SYNTHETIC.matcher(e164).matches();
        if (synthetic && "dev".equals(env)) return DEV_SYNTHETIC_SENDS_PER_PHONE_PER_HOUR;
        long left = elevatedUntilEpochSeconds - nowMillis / 1000;
        boolean elevated = synthetic && "local".equals(env) && left > 0 && left <= MAX_ELEVATION_SECONDS;
        return elevated ? Math.max(sendsPerPhonePerHour, elevatedSendsPerPhonePerHour) : sendsPerPhonePerHour;
    }

    private static long epochSeconds(String v) {
        try {
            return v == null ? 0 : Long.parseLong(v.strip());
        } catch (NumberFormatException e) {
            return 0;
        }
    }

    private static int bounded(Map<String, String> c, String k, int def, int min, int max) {
        try {
            int v = Integer.parseInt(c.getOrDefault(k, String.valueOf(def)).strip());
            return Math.max(min, Math.min(max, v));
        } catch (NumberFormatException e) {
            return def;
        }
    }
}
