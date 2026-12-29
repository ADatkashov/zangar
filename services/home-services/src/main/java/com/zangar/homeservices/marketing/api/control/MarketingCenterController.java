package com.zangar.homeservices.marketing.api.control;

import com.zangar.homeservices.marketing.application.control.MarketingDashboardService;
import com.zangar.homeservices.marketing.application.MarketingFlags;
import com.zangar.homeservices.marketing.application.control.MarketingListingService;
import com.zangar.homeservices.marketing.application.control.DashboardModels.Dashboard;
import com.zangar.homeservices.marketing.application.control.ListingModels.CampaignPage;
import com.zangar.homeservices.marketing.application.control.ListingModels.MailingPage;
import com.zangar.homeservices.marketing.application.control.ListingModels.Page;
import com.zangar.homeservices.marketing.application.control.ListingModels.PromoRow;
import java.time.OffsetDateTime;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Read models for the Control marketing screens 081, 082, 085 and 087 (role control, enforced by SecurityConfig and here). */
@RestController
@RequestMapping("/api/v1/control/marketing")
class MarketingCenterController {
    private static final String MARKETING_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_READ')";

    private final MarketingDashboardService dashboard;
    private final MarketingListingService listing;
    private final MarketingFlags flags;

    MarketingCenterController(MarketingDashboardService dashboard, MarketingListingService listing, MarketingFlags flags) {
        this.dashboard = dashboard;
        this.listing = listing;
        this.flags = flags;
    }

    @GetMapping("/dashboard")
    @PreAuthorize(MARKETING_READ)
    Dashboard dashboard(@RequestParam(required = false) OffsetDateTime from,
                                                  @RequestParam(required = false) OffsetDateTime to) {
        return dashboard.dashboard(from, to);
    }

    @GetMapping("/promos/page")
    @PreAuthorize(MARKETING_READ)
    Page<PromoRow> promos(
            @RequestParam(required = false) String status, @RequestParam(required = false) String kind, @RequestParam(required = false) String q,
            @RequestParam(required = false) OffsetDateTime from,
            @RequestParam(required = false) OffsetDateTime to,
            @RequestParam(defaultValue = "0") int offset, @RequestParam(defaultValue = "20") int limit) {
        flags.require("marketing.promo_codes");
        return listing.promos(status, kind, q, from, to, offset, limit);
    }

    @GetMapping("/campaigns/page")
    @PreAuthorize(MARKETING_READ)
    CampaignPage campaigns(
            @RequestParam(required = false) String status, @RequestParam(required = false) String channel,
            @RequestParam(required = false) String objective, @RequestParam(required = false) String q,
            @RequestParam(required = false) OffsetDateTime from,
            @RequestParam(required = false) OffsetDateTime to,
            @RequestParam(defaultValue = "0") int offset, @RequestParam(defaultValue = "20") int limit) {
        flags.require("marketing.campaigns");
        return listing.campaigns(status, channel, objective, q, from, to, offset, limit);
    }

    @GetMapping("/mailings")
    @PreAuthorize(MARKETING_READ)
    MailingPage mailings(
            @RequestParam(required = false) String channel, @RequestParam(required = false) String status, @RequestParam(required = false) String q,
            @RequestParam(required = false) OffsetDateTime from,
            @RequestParam(required = false) OffsetDateTime to,
            @RequestParam(defaultValue = "0") int offset, @RequestParam(defaultValue = "20") int limit) {
        flags.require("marketing.campaigns");
        return listing.mailings(channel, status, q, from, to, offset, limit);
    }
}
