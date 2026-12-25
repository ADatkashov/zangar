package com.zangar.homeservices.marketing.application.control;

import com.zangar.homeservices.web.ApiException;
import java.time.Duration;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import com.zangar.homeservices.marketing.application.control.OverviewModels.Overview;
import com.zangar.homeservices.marketing.application.control.OverviewModels.Unavailable;
import com.zangar.homeservices.marketing.infrastructure.MarketingDashboardRepository;

/**
 * Marketing overview numbers. Only values that can be derived from real stored data are returned; a metric the platform
 * cannot yet compute is listed under {@code unavailable} with the reason, never invented (CAC, ROAS, LTV need ad-spend
 * ingestion or attribution that does not exist yet).
 */
@Service
public class MarketingOverviewService {
    private final MarketingDashboardRepository repository;

    MarketingOverviewService(MarketingDashboardRepository repository) {
        this.repository = repository;
    }

    /** Both bounds are optional: the default is the last 31 days up to tomorrow. */
    public Overview overview(OffsetDateTime requestedFrom, OffsetDateTime requestedTo) {
        OffsetDateTime to = requestedTo == null ? OffsetDateTime.now().plusDays(1) : requestedTo;
        OffsetDateTime from = requestedFrom == null ? to.minusDays(31) : requestedFrom;
        if (!to.isAfter(from) || Duration.between(from, to).toDays() > 366) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_period", "The reporting period is invalid");
        }
        Map<String, Long> byStatus = repository.campaignsByStatus();
        var promo = repository.redeemedPromoTotals(from, to);
        Map<String, Long> events = repository.eventsByName(from, to);
        long imp = events.getOrDefault("banner_impression", 0L);
        long clk = events.getOrDefault("banner_clicked", 0L);
        Long ctr = imp > 0 ? clk * 10_000 / imp : null;
        boolean hasData = !byStatus.isEmpty() || promo.redemptions() > 0 || !events.isEmpty();
        List<Unavailable> unavailable = List.of(
                new Unavailable("cac", "Needs ad-spend ingestion and attribution (not built yet)"),
                new Unavailable("cpa", "Needs ad-spend ingestion (not built yet)"),
                new Unavailable("cpi", "Needs an install-attribution provider (not configured)"),
                new Unavailable("roas", "Needs ad-spend ingestion (not built yet)"),
                new Unavailable("ltv", "Needs cohort history; too little data"),
                new Unavailable("retention", "Needs cohort history; too little data"),
                new Unavailable("churn", "Needs cohort history; too little data"));
        return new Overview(from.toString(), to.toString(), byStatus, promo.redemptions(), promo.discountTenge(), promo.platformFundedTenge(),
                promo.partnerFundedTenge(), events, ctr, hasData, unavailable);
    }
}
