package kz.zangar.identity.otp;

import java.nio.charset.StandardCharsets;
import java.security.SecureRandom;

/** Process-wide settings read once at startup from the environment (secrets come from the platform, never from the image). */
public final class Settings {
    public final String env;
    public final String providerId;
    public final OtpService.Hasher hasher;
    public final TestNumbers testNumbers;
    /** Native (in-app) phone sign-in endpoints exist only when this is explicitly switched on (ZANGAR_NATIVE_OTP=1); default off. */
    public final boolean nativeOtp;
    /** Non-null only when {@code providerId} is {@code autocall}; the token inside is a secret and is never logged. */
    public final AutocallSmsProvider.Config autocall;
    /** Non-null only when {@code providerId} is {@code mobizon}; the API key inside is a secret and is never logged. */
    public final MobizonSmsProvider.Config mobizon;
    public final ResilientSmsProvider.Shared smsShared = new ResilientSmsProvider.Shared();

    // Package-private (not public API): Settings.load is the production entry point; unit tests build instances directly.
    Settings(String env, String providerId, OtpService.Hasher hasher, TestNumbers testNumbers, boolean nativeOtp,
                     AutocallSmsProvider.Config autocall, MobizonSmsProvider.Config mobizon) {
        this.env = env;
        this.providerId = providerId;
        this.hasher = hasher;
        this.testNumbers = testNumbers;
        this.nativeOtp = nativeOtp;
        this.autocall = autocall;
        this.mobizon = mobizon;
    }

    private static volatile Settings instance;

    /**
     * Terraform creates the Render service with the placeholder "unset-..." until the Identity Render Secrets workflow writes a
     * real pepper. A placeholder is public knowledge (it is in Git), so Keycloak must refuse to start with it whatever the
     * order in which the owner ran the provisioning steps.
     */
    static void rejectPlaceholder(String pepper) {
        if (pepper != null && pepper.strip().toLowerCase().startsWith("unset-")) {
            throw new IllegalStateException("ZANGAR_OTP_PEPPER is still the Terraform placeholder: run the Identity Render Secrets workflow first");
        }
    }

    /** Fails (and therefore aborts Keycloak startup) on any production-unsafe combination. */
    public static synchronized Settings load(java.util.function.Function<String, String> getenv) {
        if (instance != null) return instance;
        String env = getenv.apply("ZANGAR_ENV");
        String provider = getenv.apply("ZANGAR_SMS_PROVIDER");
        SmsProviders.validate(env, provider, getenv.apply("ZANGAR_OTP_FIXED_CODE"));
        TestNumbers testNumbers = TestNumbers.parse(env, getenv.apply("ZANGAR_OTP_TEST_NUMBERS"), getenv.apply("ZANGAR_OTP_TEST_CODE"));
        String pepper = getenv.apply("ZANGAR_OTP_PEPPER");
        rejectPlaceholder(pepper);
        byte[] key;
        if (pepper != null && pepper.length() >= 32) {
            key = pepper.getBytes(StandardCharsets.UTF_8);
        } else if ("local".equalsIgnoreCase(env)) {
            key = new byte[32];   // LOCAL only: an ephemeral pepper is acceptable for a single throwaway instance
            new SecureRandom().nextBytes(key);
        } else {
            throw new IllegalStateException("ZANGAR_OTP_PEPPER (>= 32 chars, from the secret store) is required outside local");
        }
        AutocallSmsProvider.Config autocall = AutocallSmsProvider.ID.equals(provider) ? parseAutocall(getenv) : null;
        MobizonSmsProvider.Config mobizon = MobizonSmsProvider.ID.equals(provider) ? parseMobizon(getenv) : null;
        rejectStrayProviderSecrets(getenv, provider);
        instance = new Settings(env.strip().toLowerCase(), provider, new OtpService.Hasher(key), testNumbers,
                "1".equals(getenv.apply("ZANGAR_NATIVE_OTP")), autocall, mobizon);
        return instance;
    }

    /** A selected real provider without its secret must abort startup (fail closed), never silently fall back to fake. */
    private static String requireProviderSecret(String value, String name, String provider) {
        if (value == null || value.isBlank()) {
            throw new IllegalStateException(name + " is required when ZANGAR_SMS_PROVIDER=" + provider + " (set it in the secret store, never in Git)");
        }
        if (value.strip().toLowerCase().startsWith("unset-")) {
            throw new IllegalStateException(name + " is still a placeholder: put the real vendor credential in the secret store first");
        }
        if (value.strip().length() < 16) {
            throw new IllegalStateException(name + " looks truncated (< 16 chars): put the full vendor credential in the secret store");
        }
        return value.strip();
    }

    static AutocallSmsProvider.Config parseAutocall(java.util.function.Function<String, String> getenv) {
        String token = requireProviderSecret(getenv.apply("ZANGAR_AUTOCALL_TOKEN"), "ZANGAR_AUTOCALL_TOKEN", AutocallSmsProvider.ID);
        String channel = getenv.apply("ZANGAR_OTP_CHANNEL");
        channel = channel == null || channel.isBlank() ? "sms" : channel.strip().toLowerCase();
        String fallback = getenv.apply("ZANGAR_OTP_CHANNEL_FALLBACK");
        boolean fallbackSms = fallback != null && !fallback.isBlank();
        if (fallbackSms && !"sms".equalsIgnoreCase(fallback.strip())) {
            throw new IllegalStateException("ZANGAR_OTP_CHANNEL_FALLBACK only supports 'sms' (telegram -> sms)");
        }
        String brand = getenv.apply("ZANGAR_AUTOCALL_BRAND");
        if (brand != null && !brand.isBlank() && !("sms".equals(channel) || fallbackSms)) {
            throw new IllegalStateException("ZANGAR_AUTOCALL_BRAND applies to the sms channel only; it would be silently ignored on channel=" + channel);
        }
        return new AutocallSmsProvider.Config(token, channel, fallbackSms,
                brand == null || brand.isBlank() ? null : brand.strip(),
                getenv.apply("ZANGAR_AUTOCALL_LANGUAGE"), getenv.apply("ZANGAR_AUTOCALL_BASE_URL"));
    }

    static MobizonSmsProvider.Config parseMobizon(java.util.function.Function<String, String> getenv) {
        String apiKey = requireProviderSecret(getenv.apply("ZANGAR_MOBIZON_API_KEY"), "ZANGAR_MOBIZON_API_KEY", MobizonSmsProvider.ID);
        String from = getenv.apply("ZANGAR_MOBIZON_FROM");
        return new MobizonSmsProvider.Config(apiKey, from == null || from.isBlank() ? null : from.strip(), getenv.apply("ZANGAR_MOBIZON_URL"));
    }

    /** Vendor secrets for a provider that is NOT selected almost always mean a half-finished cut-over: refuse to start. */
    private static void rejectStrayProviderSecrets(java.util.function.Function<String, String> getenv, String provider) {
        if (!AutocallSmsProvider.ID.equals(provider) && isSet(getenv.apply("ZANGAR_AUTOCALL_TOKEN"))) {
            throw new IllegalStateException("ZANGAR_AUTOCALL_TOKEN is set but ZANGAR_SMS_PROVIDER=" + provider + ": remove it or select the autocall provider");
        }
        if (!MobizonSmsProvider.ID.equals(provider) && isSet(getenv.apply("ZANGAR_MOBIZON_API_KEY"))) {
            throw new IllegalStateException("ZANGAR_MOBIZON_API_KEY is set but ZANGAR_SMS_PROVIDER=" + provider + ": remove it or select the mobizon provider");
        }
        if (!AutocallSmsProvider.ID.equals(provider) && (isSet(getenv.apply("ZANGAR_OTP_CHANNEL")) || isSet(getenv.apply("ZANGAR_OTP_CHANNEL_FALLBACK")))) {
            throw new IllegalStateException("ZANGAR_OTP_CHANNEL/ZANGAR_OTP_CHANNEL_FALLBACK apply only to the autocall provider (selected: " + provider + ")");
        }
    }

    private static boolean isSet(String v) { return v != null && !v.isBlank(); }

    public static Settings get() {
        Settings s = instance;
        if (s == null) throw new IllegalStateException("phone OTP SPI not initialized");
        return s;
    }

    public boolean fakeAllowed() { return SmsProviders.fakeAllowed(env, providerId); }
}
