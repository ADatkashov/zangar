package com.zangar.homeservices.marketing.application.control;

import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import com.zangar.homeservices.marketing.application.control.ListingModels.CampaignPage;
import com.zangar.homeservices.marketing.application.control.ListingModels.MailingPage;
import com.zangar.homeservices.marketing.application.control.ListingModels.Page;
import com.zangar.homeservices.marketing.application.control.ListingModels.PromoRow;
import com.zangar.homeservices.marketing.infrastructure.MarketingListingRepository;

/**
 * Server-side paged, filterable read models for the Control marketing screens (slots 082, 085, 087). Pagination is
 * bounded (limit 1..100); every filter is validated; status counts ignore the search/period filters so the tab
 * badges stay stable, exactly like the reference.
 */
@Service
public class MarketingListingService {
    private static final List<String> UNAVAILABLE_MAILING_DATA = List.of("delivered (the push provider only reports acceptance)", "email and sms delivery (no provider is connected)", "templates tab (texts live in the campaign creative)");

    private final MarketingListingRepository repository;

    MarketingListingService(MarketingListingRepository repository) {
        this.repository = repository;
    }

    static int boundedLimit(int limit) {
        return Math.min(Math.max(limit, 1), 100);
    }

    static int boundedOffset(int offset) {
        return Math.max(offset, 0);
    }

    /** Escapes LIKE wildcards so a search term is always a literal. */
    static String like(String q) {
        if (q == null || q.isBlank()) return null;
        String s = q.strip();
        if (s.length() > 80) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_query", "Search text is too long");
        return "%" + s.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_") + "%";
    }

    private static void require(String value, String allowedRegex, String what) {
        if (value != null && !value.matches(allowedRegex)) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_" + what, "Unknown " + what);
    }

    // ---- promo codes (085) ---------------------------------------------------------------------------------------------

    @Transactional(readOnly = true)
    public Page<PromoRow> promos(String status, String kind, String q, OffsetDateTime from, OffsetDateTime to, int offset, int limit) {
        require(status, "active|scheduled|completed|disabled", "status");
        require(kind, "fixed|percent", "kind");
        return repository.promos(status, kind, like(q), from, to, boundedOffset(offset), boundedLimit(limit));
    }

    // ---- campaigns (082) -----------------------------------------------------------------------------------------------

    @Transactional(readOnly = true)
    public CampaignPage campaigns(String status, String channel, String objective, String q, OffsetDateTime from, OffsetDateTime to, int offset, int limit) {
        require(status, "DRAFT|SCHEDULED|ACTIVE|PAUSED|COMPLETED|ARCHIVED|CANCELLED|FAILED", "status");
        require(channel, "in_app_banner|push|sms|email|referral|google_ads|meta_ads|tiktok_ads|influencer|offline_qr|organic", "channel");
        require(objective, "acquisition|activation|retention|winback|awareness|slot_fill", "objective");
        return repository.campaigns(status, channel, objective, like(q), from, to, boundedOffset(offset), boundedLimit(limit));
    }

    // ---- mailings: push / email / sms campaigns (087) --------------------------------------------------------------------

    @Transactional(readOnly = true)
    public MailingPage mailings(String channel, String status, String q, OffsetDateTime from, OffsetDateTime to, int offset, int limit) {
        require(channel, "push|sms|email", "channel");
        require(status, "DRAFT|SCHEDULED|ACTIVE|PAUSED|COMPLETED|ARCHIVED|CANCELLED|FAILED", "status");
        return repository.mailings(channel, status, like(q), from, to, boundedOffset(offset), boundedLimit(limit), UNAVAILABLE_MAILING_DATA);
    }
}
