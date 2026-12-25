package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import java.util.regex.Pattern;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import com.zangar.homeservices.marketing.application.AttributionModels.Summary;
import com.zangar.homeservices.marketing.domain.AttributionRules;
import com.zangar.homeservices.marketing.domain.AttributionRules.Row;
import com.zangar.homeservices.marketing.infrastructure.AttributionRepository;
import com.zangar.homeservices.marketing.infrastructure.CampaignRepository;

/**
 * First-party, best-effort attribution. A touch is recorded when the customer arrives through a tracked link or campaign;
 * the first/last-touch models are computed on read over succeeded payments. Without ad-spend data there is no CAC or ROAS here,
 * and groups smaller than {@link #DEFAULT_MIN_GROUP} customers are merged so a row cannot identify a person.
 */
@Service
public class AttributionService {
    static final int DEFAULT_MIN_GROUP = 5;
    static final int MAX_TOUCHES_PER_DAY = 20;
    private static final Pattern TOKEN = Pattern.compile("^[a-z0-9][a-z0-9_-]{0,39}$");

    private final AttributionRepository repository;
    private final CampaignRepository campaigns;
    private final int minGroup;

    AttributionService(AttributionRepository repository, CampaignRepository campaigns,
                       @Value("${zangar.marketing.attribution-min-group:5}") int minGroup) {
        this.repository = repository;
        this.campaigns = campaigns;
        this.minGroup = Math.max(1, minGroup);
    }

    /** Returns false when the touch was a duplicate within the hour or over the daily limit (silently ignored, never an error for the app). */
    @Transactional
    public boolean touch(String subject, String source, String medium, UUID campaignId) {
        String src = normalize(source, null);
        String med = normalize(medium, "none");
        if (src == null || med == null) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_attribution", "source and medium are lowercase tokens up to 40 characters");
        if (campaignId != null && !campaigns.exists(campaignId)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_attribution", "Unknown campaign");
        }
        long today = repository.touchesInLastDay(subject);
        if (today >= MAX_TOUCHES_PER_DAY) return false;
        if (repository.touchedWithinHour(subject, src, med, campaignId)) return false;
        repository.insert(subject, src, med, campaignId);
        return true;
    }

    @Transactional(readOnly = true)
    public Summary summary(String model, OffsetDateTime from, OffsetDateTime to) {
        String order = switch (model) {
            case "first_touch" -> "ASC";
            case "last_touch" -> "DESC";
            default -> throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "model must be first_touch or last_touch");
        };
        if (!to.isAfter(from) || from.plusDays(366).isBefore(to)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Period must be positive and at most 366 days");
        }
        // order is a fixed keyword chosen above, never user text.
        List<Row> raw = repository.touchedOrders(order, from, to);
        long totalOrders = repository.paidOrders(from, to);
        long totalRevenue = repository.paidRevenue(from, to);
        AttributionRules.Merged merged = AttributionRules.mergeSmallGroups(raw, minGroup);
        return new Summary(model, from.toString(), to.toString(), merged.rows(), totalOrders - merged.attributedOrders(), totalOrders, totalRevenue,
                "Best-effort, first-party only; no ad-spend data, so no CAC or ROAS. Groups under " + minGroup + " customers are merged.");
    }

    private static String normalize(String v, String fallback) {
        if (v == null || v.isBlank()) return fallback;
        String s = v.strip().toLowerCase(java.util.Locale.ROOT);
        return TOKEN.matcher(s).matches() ? s : null;
    }
}
