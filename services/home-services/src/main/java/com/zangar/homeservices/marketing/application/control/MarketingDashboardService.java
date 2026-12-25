package com.zangar.homeservices.marketing.application.control;

import com.zangar.homeservices.web.ApiException;
import java.time.Duration;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import com.zangar.homeservices.marketing.application.control.DashboardModels.Dashboard;
import com.zangar.homeservices.marketing.application.control.DashboardModels.Kpi;
import com.zangar.homeservices.marketing.application.control.DashboardModels.Kpis;
import com.zangar.homeservices.marketing.application.control.OverviewModels.Unavailable;
import com.zangar.homeservices.marketing.infrastructure.MarketingDashboardRepository;

/**
 * Marketing dashboard (slot 081). Every number is derived from stored first-party data: client banner events, paid orders
 * ({@code payment_intent}), promo redemptions and attribution touches. Nothing is invented; a number that cannot be
 * computed is listed in {@code unavailable}. "Marketing order" = a paid order with a redeemed/reserved promo or a prior
 * attribution touch of the same customer in the 30 days before the payment (last touch, best effort).
 */
@Service
public class MarketingDashboardService {
    private final MarketingDashboardRepository repository;

    MarketingDashboardService(MarketingDashboardRepository repository) {
        this.repository = repository;
    }

    /** Both bounds are optional: the default is the last 30 days up to tomorrow. */
    @Transactional(readOnly = true)
    public Dashboard dashboard(OffsetDateTime requestedFrom, OffsetDateTime requestedTo) {
        OffsetDateTime to = requestedTo == null ? OffsetDateTime.now().plusDays(1) : requestedTo;
        OffsetDateTime from = requestedFrom == null ? to.minus(Duration.ofDays(30)) : requestedFrom;
        if (!to.isAfter(from) || Duration.between(from, to).toDays() > 366) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_period", "The reporting period is invalid");
        }
        OffsetDateTime prevFrom = from.minus(Duration.between(from, to));
        long[] cur = repository.totals(from, to);
        long[] prev = repository.totals(prevFrom, from);
        Kpis kpis = new Kpis(new Kpi(cur[0], prev[0]), new Kpi(cur[1], prev[1]), new Kpi(cur[2], prev[2]), new Kpi(cur[3], prev[3]),
                bps(cur[2], cur[1]), bps(prev[2], prev[1]));
        return new Dashboard(from.toString(), to.toString(), kpis, repository.series(from, to), repository.sources(from, to), repository.banners(from, to), repository.activities(from, to),
                Map.of("marketingOrders", "Paid orders with a promo redemption or an attribution touch in the 30 days before payment (last touch)",
                        "conversion", "Marketing orders divided by banner clicks in the period",
                        "sources", "promo wins over campaign touch; other = touch without a campaign"),
                List.of(new Unavailable("bannerOrders", "Banner clicks are not linked to orders (no click-to-order attribution)"),
                        new Unavailable("adSpend", "No paid-ads spend ingestion; spend is limited to promo budgets")));
    }

    private static Long bps(long orders, long clicks) {
        return clicks > 0 ? orders * 10_000 / clicks : null;
    }
}
