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
    public final ResilientSmsProvider.Shared smsShared = new ResilientSmsProvider.Shared();

    private Settings(String env, String providerId, OtpService.Hasher hasher, TestNumbers testNumbers, boolean nativeOtp) {
        this.env = env;
        this.providerId = providerId;
        this.hasher = hasher;
        this.testNumbers = testNumbers;
        this.nativeOtp = nativeOtp;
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
        instance = new Settings(env.strip().toLowerCase(), provider, new OtpService.Hasher(key), testNumbers, "1".equals(getenv.apply("ZANGAR_NATIVE_OTP")));
        return instance;
    }

    public static Settings get() {
        Settings s = instance;
        if (s == null) throw new IllegalStateException("phone OTP SPI not initialized");
        return s;
    }

    public boolean fakeAllowed() { return SmsProviders.fakeAllowed(env, providerId); }
}
