package com.zangar.homeservices.marketing.api.client;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.Base64;
import java.util.Map;
import org.springframework.web.util.HtmlUtils;

/**
 * The landing page of a link: static HTML with one inline style sheet. No script, no external resource, no redirect and nothing about
 * the visitor. Every address on it is built here or comes from configuration, and everything inserted is escaped.
 */
final class DeepLinkPage {
    private static final String STYLE = "body{margin:0;font-family:system-ui,sans-serif;background:#f6f7fb;color:#14161f;"
            + "display:flex;min-height:100vh;align-items:center;justify-content:center}"
            + "main{max-width:22rem;padding:1.5rem;text-align:center}h1{font-size:1.5rem}"
            + "a.button{display:block;margin:.75rem 0;padding:.9rem 1rem;border-radius:.9rem;background:#3b3fd8;color:#fff;"
            + "font-weight:600;text-decoration:none}a{color:#3b3fd8}nav{margin-top:2rem}nav a{margin:0 .5rem}";

    /** Allows exactly this style sheet and nothing else. */
    static final String CONTENT_SECURITY_POLICY = "default-src 'none'; style-src 'sha256-" + hash(STYLE)
            + "'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'";

    record Texts(String lead, String open, String android, String ios, String noStore, String unavailable, String unavailableLead) {}

    private static final Map<String, Texts> TEXTS = Map.of(
            "ru", new Texts("Откройте эту ссылку в приложении ZANGAR.", "Открыть в приложении", "Скачать для Android",
                    "Скачать для iPhone", "Ссылки на установку приложения пока не добавлены.", "Ссылка недоступна",
                    "Возможно, срок её действия закончился или она ещё не включена."),
            "kk", new Texts("Бұл сілтемені ZANGAR қосымшасында ашыңыз.", "Қосымшада ашу", "Android үшін жүктеу",
                    "iPhone үшін жүктеу", "Қосымшаны орнату сілтемелері әзірге қосылмаған.", "Сілтеме қолжетімсіз",
                    "Оның мерзімі аяқталған немесе ол әлі қосылмаған болуы мүмкін."),
            "en", new Texts("Open this link in the ZANGAR app.", "Open in the app", "Get it for Android", "Get it for iPhone",
                    "Install links for the app have not been added yet.", "This link is not available",
                    "It may have expired or is not switched on yet."));

    private DeepLinkPage() {}

    static boolean supports(String language) {
        return language != null && TEXTS.containsKey(language);
    }

    /** {@code appLink} is null when the link does not resolve; store addresses are null when not configured. */
    static String render(String language, String appLink, String androidStore, String iosStore) {
        Texts t = TEXTS.get(language);
        String title = appLink == null ? t.unavailable() : "ZANGAR";
        var body = new StringBuilder();
        if (appLink == null) {
            body.append("<p>").append(t.unavailableLead()).append("</p>");
        } else {
            body.append("<p>").append(t.lead()).append("</p>").append(button(appLink, t.open()));
            if (androidStore != null) body.append(button(androidStore, t.android()));
            if (iosStore != null) body.append(button(iosStore, t.ios()));
            if (androidStore == null && iosStore == null) body.append("<p>").append(t.noStore()).append("</p>");
        }
        return "<!doctype html><html lang=\"" + language + "\"><head><meta charset=\"utf-8\">"
                + "<meta name=\"viewport\" content=\"width=device-width,initial-scale=1\"><meta name=\"robots\" content=\"noindex\">"
                + "<title>" + title + "</title><style>" + STYLE + "</style></head><body><main><h1>" + title + "</h1>" + body
                + "<nav><a href=\"?lang=kk\">Қазақша</a><a href=\"?lang=ru\">Русский</a><a href=\"?lang=en\">English</a></nav>"
                + "</main></body></html>";
    }

    private static String button(String href, String label) {
        return "<a class=\"button\" rel=\"noreferrer\" href=\"" + HtmlUtils.htmlEscape(href, "UTF-8") + "\">" + label + "</a>";
    }

    private static String hash(String text) {
        try {
            return Base64.getEncoder().encodeToString(MessageDigest.getInstance("SHA-256").digest(text.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }
}
