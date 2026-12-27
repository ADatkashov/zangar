package kz.zangar.identity.otp;

import java.util.Locale;

/**
 * The SMS texts in the three product languages. Rules for every text: at most one SMS segment (70 UCS-2 characters for Cyrillic,
 * 160 for the Latin English text); a code text carries exactly one run of six digits ({@link VendorHttp#extractCode}) next to the
 * word "code"/"код", which is what keyboard one-time-code autofill looks for.
 */
public final class OtpMessages {
    private OtpMessages() {}

    public enum Language {
        RU("ZANGAR: код %s. Никому его не сообщайте.",
                "ZANGAR: номер вашего аккаунта изменён. Не вы? Напишите в поддержку."),
        KK("ZANGAR: код %s. Оны ешкімге айтпаңыз.",
                "ZANGAR: аккаунт нөмірі өзгертілді. Бұл сіз емес пе? Қолдауға жазыңыз."),
        EN("ZANGAR: %s. Do not share this code.",
                "ZANGAR: the phone number of your account was changed. If this was not you, contact support at once.");

        private final String codeText;
        private final String phoneChangedText;

        Language(String codeText, String phoneChangedText) {
            this.codeText = codeText;
            this.phoneChangedText = phoneChangedText;
        }

        /** Lower-case ISO 639-1 code. */
        public String tag() { return name().toLowerCase(Locale.ROOT); }

        /** "ru", "kk-KZ", "en_US" ... ; null for anything else. */
        static Language of(String tag) {
            if (tag == null) return null;
            String primary = tag.strip().split("[-_]", 2)[0];
            for (Language l : values()) {
                if (l.tag().equalsIgnoreCase(primary)) return l;
            }
            return null;
        }
    }

    public static String code(Language language, String code) { return String.format(Locale.ROOT, language.codeText, code); }

    public static String phoneChanged(Language language) { return language.phoneChangedText; }

    /** The language of a text built by {@link #code}, for vendors that template the message themselves; null if it is not one. */
    static Language languageOfCodeText(String text) {
        String digits = VendorHttp.extractCode(text);
        if (digits == null) return null;
        for (Language l : Language.values()) {
            if (code(l, digits).equals(text)) return l;
        }
        return null;
    }

    /**
     * First recognised language of: the caller's {@code ui_locales} (space separated, in order of preference), the locale Keycloak
     * resolved for the request, the realm default. Russian, the realm default of ZANGAR, if none of them is supported.
     */
    static Language choose(String uiLocales, String resolved, String realmDefault) {
        if (uiLocales != null && uiLocales.length() <= 64) {
            for (String tag : uiLocales.strip().split("\\s+")) {
                Language l = Language.of(tag);
                if (l != null) return l;
            }
        }
        Language l = Language.of(resolved);
        if (l == null) l = Language.of(realmDefault);
        return l == null ? Language.RU : l;
    }
}
