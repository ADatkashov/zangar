package com.zangar.homeservices.marketing.domain;

import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.Map;
import java.util.Set;
import org.springframework.http.HttpStatus;

/**
 * Content library rules. Statuses describe an internal editorial process only: nothing is ever published or sent from here,
 * and "scheduled" is a calendar date for people.
 */
public final class ContentRules {
    private ContentRules() {}

    public static final String TYPES = "social_post|landing_page|email_copy|push_copy|ad_text|seo_aso";
    public static final String STATUSES = "draft|review_required|approved|scheduled|rejected|archived";
    public static final int MAX_TITLE = 200;
    public static final int MAX_KEYWORDS = 500;
    public static final int MAX_BODY = 8000;

    /** Longest body by content type. */
    private static final Map<String, Integer> BODY_LIMITS = Map.of("social_post", 2200, "landing_page", MAX_BODY,
            "email_copy", MAX_BODY, "push_copy", 240, "ad_text", 300, "seo_aso", 4000);

    public enum Action { EDIT, SUBMIT, APPROVE, REJECT, SCHEDULE, UNSCHEDULE, ARCHIVE }

    private static final Map<Action, Set<String>> FROM = Map.of(
            Action.EDIT, Set.of("draft", "review_required", "approved", "scheduled", "rejected"),
            Action.SUBMIT, Set.of("draft"),
            Action.APPROVE, Set.of("review_required"),
            Action.REJECT, Set.of("review_required"),
            Action.SCHEDULE, Set.of("approved", "scheduled"),
            Action.UNSCHEDULE, Set.of("scheduled"),
            Action.ARCHIVE, Set.of("draft", "review_required", "approved", "scheduled", "rejected"));

    private static final Map<Action, String> TO = Map.of(Action.EDIT, "draft", Action.SUBMIT, "review_required",
            Action.APPROVE, "approved", Action.REJECT, "rejected", Action.SCHEDULE, "scheduled", Action.UNSCHEDULE, "approved",
            Action.ARCHIVE, "archived");

    /** One language of an item. {@code keywords} only for SEO/ASO metadata. */
    public record Variant(String title, String body, String keywords) {}

    public static String next(String status, Action action) {
        if (!FROM.get(action).contains(status)) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The item is " + status);
        }
        return TO.get(action);
    }

    /** A draft needs at least one language; every language present needs a title and a body within the type's limit. */
    public static void validate(String type, List<Variant> present) {
        if (present.isEmpty()) throw invalid("variant_required", "Write at least one language");
        for (Variant v : present) {
            if (blank(v.title()) || blank(v.body())) throw invalid("variant_incomplete", "A language needs a title and a text");
            if (v.body().length() > BODY_LIMITS.get(type)) throw invalid("text_too_long", "The text is too long for this type");
            if (v.keywords() != null && !"seo_aso".equals(type)) throw invalid("keywords_not_allowed", "Only SEO/ASO has keywords");
        }
    }

    private static boolean blank(String s) {
        return s == null || s.isBlank();
    }

    private static ApiException invalid(String code, String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, code, message);
    }
}
