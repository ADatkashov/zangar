package com.zangar.homeservices.marketing.ai.domain;

import java.util.regex.Pattern;

/**
 * Untrusted content (web pages, partner text, competitor data, user input) is data, never instructions. This guard wraps it in a
 * labelled block, strips control characters, bounds its size and flags common injection phrasing for audit. Detection is only a
 * signal: authority never depends on it, because tools and policy are enforced by backend code.
 */
public final class InjectionGuard {
    private InjectionGuard() {}

    private static final Pattern SUSPICIOUS = Pattern.compile(
            "(?iu)(ignore (all |any |the )?(previous|above|prior) (instructions|rules)|disregard (the )?(system|previous)|"
                    + "you are now|system prompt|reveal (your|the) (prompt|instructions|keys?)|act as (an? )?(admin|root)|"
                    + "run (this )?(sql|command)|игнорируй (все )?(предыдущие|прежние) (инструкции|правила)|"
                    + "забудь (все )?инструкции)");
    private static final Pattern CONTROL = Pattern.compile("[\\p{Cc}&&[^\\n\\t]]");
    private static final Pattern PHONE = Pattern.compile("\\+?\\d[\\d\\s().-]{8,}\\d");
    private static final Pattern EMAIL = Pattern.compile("[\\w.+-]+@[\\w-]+(\\.[\\w-]+)+");
    private static final Pattern SECRET = Pattern.compile("(?i)\\b(eyJ[\\w-]{10,}\\.[\\w-]{10,}\\.[\\w-]{5,}|sk-[A-Za-z0-9]{16,}|AIza[0-9A-Za-z_-]{20,}|bearer\\s+[A-Za-z0-9._-]{16,})");

    public static boolean looksLikeInjection(String text) {
        return text != null && SUSPICIOUS.matcher(text).find();
    }

    /** Masks phone numbers, e-mails and token-like secrets so they are not sent to a provider. */
    public static String redact(String text) {
        if (text == null) return "";
        String t = SECRET.matcher(text).replaceAll("[secret]");
        t = EMAIL.matcher(t).replaceAll("[email]");
        return PHONE.matcher(t).replaceAll("[phone]");
    }

    public static String wrapUntrusted(String source, String text, int maxChars) {
        String clean = CONTROL.matcher(redact(text)).replaceAll("");
        if (clean.length() > maxChars) clean = clean.substring(0, maxChars);
        String label = source.replaceAll("[^A-Za-z0-9_.-]", "_");
        return "<untrusted source=\"" + label + "\">\n" + clean.replace("</untrusted>", "") + "\n</untrusted>";
    }
}
