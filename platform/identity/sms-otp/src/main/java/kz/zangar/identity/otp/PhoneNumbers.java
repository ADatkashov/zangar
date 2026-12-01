package kz.zangar.identity.otp;

import java.util.regex.Pattern;

/** Strict E.164 normalization. Phone numbers are never identifiers; this only makes the same number compare equal. */
public final class PhoneNumbers {
    private static final Pattern E164 = Pattern.compile("^\\+[1-9][0-9]{7,14}$");

    private PhoneNumbers() {}

    /** @return normalized E.164 (e.g. +77011234567) or null when the input is not a plausible number. */
    public static String normalize(String raw, String defaultCountryCode) {
        if (raw == null) return null;
        String s = raw.strip();
        if (s.length() > 32) return null;
        boolean plus = s.startsWith("+");
        String digits = s.replaceAll("[\\s().-]", "");
        if (plus) digits = digits.substring(1);
        if (!digits.matches("[0-9]+")) return null;
        String e164;
        if (plus) {
            e164 = "+" + digits;
        } else if (digits.startsWith("00")) {
            e164 = "+" + digits.substring(2);
        } else if (digits.length() == 11 && digits.startsWith("8") && "7".equals(defaultCountryCode)) {
            e164 = "+7" + digits.substring(1);               // 8 701 ... (KZ/RU trunk prefix)
        } else if (digits.length() == 10) {
            e164 = "+" + defaultCountryCode + digits;        // national significant number
        } else {
            e164 = "+" + digits;
        }
        return E164.matcher(e164).matches() ? e164 : null;
    }

    /** Masked form for UI: +7 701 *** ** 67. Never log or store the full number in plain text outside the user record. */
    public static String mask(String e164) {
        if (e164 == null || e164.length() < 6) return "***";
        return e164.substring(0, 2) + " " + "*".repeat(Math.max(3, e164.length() - 5)) + " " + e164.substring(e164.length() - 2);
    }
}
