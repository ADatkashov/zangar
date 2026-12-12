package kz.zangar.identity.otp;

import java.util.Set;

/** Selects the provider and enforces the production guard. Any violation throws, which aborts Keycloak startup. */
public final class SmsProviders {
    public static final Set<String> NON_PRODUCTION = Set.of("local", "dev", "test");
    /** Every provider this build can construct. Selecting one still requires its own secret (see {@link Settings}). */
    public static final Set<String> KNOWN = Set.of("fake", AutocallSmsProvider.ID, MobizonSmsProvider.ID);

    private SmsProviders() {}

    /**
     * @param env       ZANGAR_ENV: local|dev|test|prod. Missing or unknown is treated as production (fail safe).
     * @param provider  ZANGAR_SMS_PROVIDER: fake (non-production only), autocall, mobizon.
     * @param fixedCode ZANGAR_OTP_FIXED_CODE: a test bypass that is NOT implemented; it must be absent everywhere.
     */
    public static void validate(String env, String provider, String fixedCode) {
        String e = env == null ? "" : env.strip().toLowerCase();
        if (fixedCode != null && !fixedCode.isBlank()) {
            throw new IllegalStateException("ZANGAR_OTP_FIXED_CODE is a forbidden OTP bypass and must not be set in any environment");
        }
        if (provider == null || provider.isBlank()) {
            throw new IllegalStateException("ZANGAR_SMS_PROVIDER must be set");
        }
        if ("fake".equals(provider) && !NON_PRODUCTION.contains(e)) {
            throw new IllegalStateException("FakeSmsProvider is forbidden unless ZANGAR_ENV is local, dev or test (got '" + e + "')");
        }
        if (!KNOWN.contains(provider)) {
            throw new IllegalStateException("Unknown SMS provider '" + provider + "': known providers are " + KNOWN);
        }
    }

    public static boolean fakeAllowed(String env, String provider) {
        return "fake".equals(provider) && env != null && NON_PRODUCTION.contains(env.strip().toLowerCase());
    }

    /** Builds the raw (unwrapped) provider for the settings selected at startup. Production wraps it in {@link ResilientSmsProvider}. */
    public static SmsProvider create(Settings s, AtomicStore store) {
        return switch (s.providerId) {
            case "fake" -> new FakeSmsProvider(store, s.hasher);
            case AutocallSmsProvider.ID -> new AutocallSmsProvider(s.autocall);
            case MobizonSmsProvider.ID -> new MobizonSmsProvider(s.mobizon);
            default -> throw new IllegalStateException("unknown SMS provider '" + s.providerId + "'");
        };
    }
}
