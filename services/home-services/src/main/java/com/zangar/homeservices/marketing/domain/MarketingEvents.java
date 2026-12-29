package com.zangar.homeservices.marketing.domain;

import java.util.Map;
import java.util.Set;

/**
 * Versioned marketing event catalog (docs/marketing/MARKETING_EVENT_CATALOG.md). The backend is the source of truth for orders
 * and money (order_*, referral_* and promo_* are emitted by the server); client events are limited to the allow-list below.
 * Property keys never carry personal data: subjects are stored only as a hash. Text values must look like a code (no spaces,
 * no {@code +} or {@code @}, not a long digit run), so free text such as a search query, a phone or an e-mail is not stored.
 */
public final class MarketingEvents {
    private MarketingEvents() {}

    private static final java.util.regex.Pattern CODE = java.util.regex.Pattern.compile("[\\p{L}\\p{N}_.:\\-]{1,80}");
    private static final java.util.regex.Pattern LONG_NUMBER = java.util.regex.Pattern.compile("[0-9]{9,}");

    public record Definition(String name, int version, String source, Set<String> allowedProps) {}

    private static Definition d(String name, String source, String... props) {
        return new Definition(name, 1, source, Set.of(props));
    }

    private static final Map<String, Definition> CATALOG = Map.ofEntries(
            e(d("app_open", "client", "source", "medium", "campaign")),
            e(d("onboarding_started", "client", "source")),
            e(d("onboarding_completed", "client", "source")),
            e(d("registration_started", "client", "source")),
            e(d("registration_completed", "backend", "source")),
            e(d("login_completed", "client", "method")),
            e(d("home_viewed", "client")),
            e(d("search_performed", "client", "category", "results_count")),
            e(d("category_viewed", "client", "category")),
            e(d("service_viewed", "client", "service")),
            e(d("favourite_added", "backend", "service")),
            e(d("banner_impression", "client", "banner", "variant", "slot")),
            e(d("banner_clicked", "client", "banner", "variant", "slot")),
            e(d("campaign_viewed", "client", "campaign")),
            e(d("promotion_viewed", "client", "promo")),
            e(d("promotion_clicked", "client", "promo")),
            e(d("promo_code_applied", "backend", "promo", "discount_tenge")),
            e(d("promo_code_rejected", "backend", "reason")),
            e(d("referral_link_opened", "client", "referral")),
            e(d("referral_used", "backend", "referral")),
            e(d("referral_registered", "backend", "referral")),
            e(d("referral_qualified", "backend", "referral")),
            e(d("referral_rewarded", "backend", "referral", "reward_tenge")),
            e(d("booking_started", "client", "service")),
            e(d("booking_created", "backend", "service")),
            e(d("booking_confirmed", "backend", "service")),
            e(d("booking_cancelled", "backend", "service", "reason")),
            e(d("booking_completed", "backend", "service")),
            e(d("payment_method_selected", "client", "method")),
            e(d("order_paid", "backend", "amount_tenge")),
            e(d("order_completed", "backend", "amount_tenge")),
            e(d("order_cancelled", "backend", "reason")),
            e(d("order_refunded", "backend", "amount_tenge")),
            e(d("repeat_order", "backend", "service")),
            e(d("review_submitted", "backend", "service", "rating")),
            e(d("push_opened", "client", "campaign", "category")),
            e(d("notification_opened", "client", "campaign", "category")),
            e(d("partner_registered", "backend", "source")),
            e(d("partner_onboarding_completed", "backend", "source")),
            e(d("specialist_registered", "backend", "source")),
            e(d("specialist_activated", "backend", "source")),
            e(d("marketing_opt_out", "backend", "channel")));

    private static Map.Entry<String, Definition> e(Definition d) {
        return Map.entry(d.name(), d);
    }

    public static Definition find(String name) {
        return CATALOG.get(name);
    }

    public static java.util.Collection<Definition> all() {
        return CATALOG.values().stream().sorted(java.util.Comparator.comparing(Definition::name)).toList();
    }

    /** Whether a client (not the backend) may report this event over the public ingest endpoint. */
    public static boolean clientReportable(String name) {
        Definition def = CATALOG.get(name);
        return def != null && "client".equals(def.source());
    }

    /** Returns only the properties the catalog allows for the event; everything else is dropped, never stored. */
    public static Map<String, Object> sanitize(Definition def, Map<String, Object> props) {
        if (props == null) {
            return Map.of();
        }
        java.util.LinkedHashMap<String, Object> out = new java.util.LinkedHashMap<>();
        props.forEach((k, v) -> {
            if (def.allowedProps().contains(k) && (v instanceof Number || v instanceof Boolean
                    || (v instanceof String s && CODE.matcher(s).matches() && !LONG_NUMBER.matcher(s).matches() && !phoneLike(s)))) {
                out.put(k, v);
            }
        });
        return out;
    }

    /** Digits split by separators, such as a phone number; a plain date has only eight digits. */
    private static boolean phoneLike(String value) {
        return value.matches("[+0-9._ -]+") && value.chars().filter(Character::isDigit).count() >= 9;
    }
}
