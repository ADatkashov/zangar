package kz.zangar.identity.otp;

import java.util.Map;

/** All values are configurable per authentication flow (authenticator config); these are the owner-approved defaults. */
public record OtpConfig(int length, int ttlSeconds, int resendCooldownSeconds, int maxAttempts,
                        int sendsPerPhonePerHour, int sendsPerIpPerHour, boolean allowRegistration, String defaultCountryCode) {

    public static OtpConfig defaults() {
        return new OtpConfig(6, 120, 60, 5, 5, 20, true, "7");
    }

    public static OtpConfig from(Map<String, String> c) {
        OtpConfig d = defaults();
        if (c == null) return d;
        return new OtpConfig(
                bounded(c, "otp.length", d.length, 4, 10),
                bounded(c, "otp.ttl", d.ttlSeconds, 30, 900),
                bounded(c, "otp.resend.cooldown", d.resendCooldownSeconds, 0, 3600),
                bounded(c, "otp.max.attempts", d.maxAttempts, 1, 10),
                bounded(c, "otp.rate.phone.hour", d.sendsPerPhonePerHour, 1, 50),
                bounded(c, "otp.rate.ip.hour", d.sendsPerIpPerHour, 1, 5000),
                Boolean.parseBoolean(c.getOrDefault("otp.allow.registration", String.valueOf(d.allowRegistration))),
                c.getOrDefault("otp.default.country", d.defaultCountryCode));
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
