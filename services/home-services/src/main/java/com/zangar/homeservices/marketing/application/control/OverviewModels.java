package com.zangar.homeservices.marketing.application.control;

import java.util.List;
import java.util.Map;

/** The Control marketing overview. */
public final class OverviewModels {
    private OverviewModels() {}

    public record Unavailable(String metric, String reason) {}

    public record Overview(String from, String to, Map<String, Long> campaignsByStatus, long promoRedemptions,
                           long promoDiscountTenge, long platformFundedTenge, long partnerFundedTenge,
                           Map<String, Long> events, Long bannerCtrBps, boolean hasData, List<Unavailable> unavailable) {}
}
