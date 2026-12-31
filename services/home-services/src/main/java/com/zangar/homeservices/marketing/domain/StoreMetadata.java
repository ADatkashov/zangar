package com.zangar.homeservices.marketing.domain;

import com.zangar.homeservices.marketing.domain.ContentRules.Variant;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Optional;
import java.util.regex.Pattern;
import java.util.stream.Collectors;

/**
 * How a library text becomes a store listing or a landing page, and what is wrong with it. The title is the app name or page
 * title; the first paragraph of the body is the subtitle, short description or meta description; the rest is the long text.
 */
public final class StoreMetadata {
    private StoreMetadata() {}

    /** Length limits per destination; 0 means the destination has no such field. */
    public enum Target {
        app_store(30, 30, 4000, 100),
        google_play(30, 80, 4000, 0),
        landing_page(60, 160, ContentRules.MAX_BODY, ContentRules.MAX_KEYWORDS);

        private final int title;
        private final int summary;
        private final int description;
        private final int keywords;

        Target(int title, int summary, int description, int keywords) {
            this.title = title;
            this.summary = summary;
            this.description = description;
            this.keywords = keywords;
        }

        public static Optional<Target> of(String name) {
            return Arrays.stream(values()).filter(t -> t.name().equals(name)).findFirst();
        }

        /** Content types that can be a source for this destination. */
        public List<String> types() {
            return this == landing_page ? List.of("seo_aso", "landing_page") : List.of("seo_aso");
        }
    }

    public record Fields(String title, String summary, String description, String keywords) {}

    /** {@code limit} and {@code length} are set for length problems, {@code match} for a forbidden claim. */
    public record Problem(String locale, String field, String code, Integer limit, Integer length, String match) {}

    private static final Pattern PARAGRAPH = Pattern.compile("\\R\\s*\\R");
    private static final Pattern PLACEHOLDER = Pattern.compile("\\{[^}\\n]{0,40}}");

    public static Fields fields(Target target, Variant v) {
        String[] parts = PARAGRAPH.split(v.body().strip(), 2);
        return new Fields(v.title().strip(), parts[0].strip(), parts.length > 1 ? parts[1].strip() : "",
                target.keywords > 0 && v.keywords() != null ? v.keywords().strip() : null);
    }

    public static List<Problem> problems(Target target, String locale, Variant variant, Claims claims) {
        if (variant == null) return List.of(new Problem(locale, "variant", "locale_missing", null, null, null));
        Fields f = fields(target, variant);
        List<Problem> out = new ArrayList<>();
        field(out, locale, "title", f.title(), target.title, claims);
        field(out, locale, "summary", f.summary(), target.summary, claims);
        field(out, locale, "description", f.description(), target.description, claims);
        if (f.keywords() != null) field(out, locale, "keywords", f.keywords(), target.keywords, claims);
        return out;
    }

    private static void field(List<Problem> out, String locale, String field, String text, int limit, Claims claims) {
        if (text.isBlank()) {
            out.add(new Problem(locale, field, "missing", null, null, null));
            return;
        }
        int length = text.codePointCount(0, text.length());
        if (length > limit) out.add(new Problem(locale, field, "too_long", limit, length, null));
        if (PLACEHOLDER.matcher(text).find()) out.add(new Problem(locale, field, "placeholder_left", null, null, null));
        claims.matches(text).forEach(m -> out.add(new Problem(locale, field, "forbidden_claim", null, null, m)));
    }

    /** The forbidden words and phrases, compiled once. */
    public static final class Claims {
        private final List<Pattern> patterns;

        public Claims(List<String> entries) {
            patterns = entries.stream().map(String::strip).filter(e -> !e.isEmpty() && !e.startsWith("# ")).map(Claims::compile).toList();
        }

        private static Pattern compile(String entry) {
            boolean stem = entry.endsWith("*");
            String words = Arrays.stream((stem ? entry.substring(0, entry.length() - 1) : entry).split(" +"))
                    .map(Pattern::quote).collect(Collectors.joining("\\s+"));
            // ё and е are written interchangeably in Russian.
            return Pattern.compile("(?<![\\p{L}\\p{N}])" + words + (stem ? "\\p{L}*" : "(?![\\p{L}\\p{N}])"),
                    Pattern.CASE_INSENSITIVE | Pattern.UNICODE_CASE);
        }

        List<String> matches(String text) {
            String plain = text.replace('ё', 'е').replace('Ё', 'Е');
            return patterns.stream().flatMap(p -> p.matcher(plain).results()).map(r -> r.group()).distinct().toList();
        }
    }
}
