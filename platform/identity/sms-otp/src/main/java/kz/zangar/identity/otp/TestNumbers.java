package kz.zangar.identity.otp;

import java.util.Set;
import java.util.regex.Pattern;

/**
 * NON-PRODUCTION convenience while no real SMS provider exists: a short, explicit list of SYNTHETIC numbers (the reserved range
 * +7701999xxxx, never real subscribers) that always receive the same code. Every other number keeps a random SecureRandom code.
 * This is deliberately NOT the forbidden global ZANGAR_OTP_FIXED_CODE bypass (that variable still aborts startup everywhere):
 * it needs both ZANGAR_OTP_TEST_NUMBERS and ZANGAR_OTP_TEST_CODE, only {@link SmsProviders#NON_PRODUCTION} environments may set them,
 * and any production/unknown environment, any number outside the reserved range or a malformed code aborts Keycloak startup.
 * Rate limits, resend cooldown, expiry and the attempt limit apply to these numbers exactly as to any other.
 */
public final class TestNumbers {
    static final Pattern SYNTHETIC = Pattern.compile("\\+7701999\\d{4}");
    private static final Pattern CODE = Pattern.compile("\\d{6}");
    private static final TestNumbers NONE = new TestNumbers(Set.of(), null);

    private final Set<String> numbers;
    private final String code;

    private TestNumbers(Set<String> numbers, String code) {
        this.numbers = numbers;
        this.code = code;
    }

    public static TestNumbers none() { return NONE; }

    /** Fails (aborting Keycloak startup) on any unsafe combination. Blank values mean "not configured". */
    public static TestNumbers parse(String env, String numbersCsv, String code) {
        boolean hasNumbers = numbersCsv != null && !numbersCsv.isBlank();
        boolean hasCode = code != null && !code.isBlank();
        if (!hasNumbers && !hasCode) return NONE;
        String e = env == null ? "" : env.strip().toLowerCase();
        if (!SmsProviders.NON_PRODUCTION.contains(e)) {
            throw new IllegalStateException("ZANGAR_OTP_TEST_NUMBERS / ZANGAR_OTP_TEST_CODE are forbidden unless ZANGAR_ENV is local, dev or test (got '" + e + "')");
        }
        if (hasNumbers != hasCode) {
            throw new IllegalStateException("ZANGAR_OTP_TEST_NUMBERS and ZANGAR_OTP_TEST_CODE must be set together");
        }
        if (!CODE.matcher(code.strip()).matches()) {
            throw new IllegalStateException("ZANGAR_OTP_TEST_CODE must be exactly 6 digits");
        }
        Set<String> set = new java.util.LinkedHashSet<>();
        for (String n : numbersCsv.split(",")) {
            String t = n.strip();
            if (!SYNTHETIC.matcher(t).matches()) {
                throw new IllegalStateException("ZANGAR_OTP_TEST_NUMBERS accepts only synthetic numbers +7701999xxxx");
            }
            set.add(t);
        }
        if (set.size() > 10) throw new IllegalStateException("ZANGAR_OTP_TEST_NUMBERS: at most 10 numbers");
        return new TestNumbers(Set.copyOf(set), code.strip());
    }

    /** The fixed code for a listed number whose configured code length is 6, otherwise null (use a random code). */
    String codeFor(String e164, int length) {
        return code != null && length == 6 && numbers.contains(e164) ? code : null;
    }

    public boolean enabled() { return code != null; }
}
