package com.zangar.homeservices.marketing.application.business;

import java.time.OffsetDateTime;
import java.util.Map;

/** A company's own marketing figures and partner-funded promo input. */
public final class PartnerMarketingModels {
    private PartnerMarketingModels() {}

    public record OrderStats(long created, long completed, long cancelled, long withPromo) {}

    /** Customer counts below the minimum group size are null. */
    public record Acquisition(Long customers, Long newCustomers, Long returningCustomers, Long repeatCustomers, Long repeatRateBps) {}

    /** Own figures; null for a member whose role has no finance access. */
    public record Money(long statedServiceValueTenge, long ordersWithoutPrice, long completedServiceValueTenge,
                        long confirmedPayments, long confirmedAmountTenge, long refundedTenge) {}

    public record PartnerStats(String from, String to, OrderStats orders, Acquisition acquisition, Money money, int minGroupSize,
                               Map<String, String> definitions) {}

    /** Funding, company, budget owner and audience targeting are never taken from the caller. */
    public record PartnerPromoInput(String code, String kind, long value, String audienceRule, Long minOrderTenge,
                                    Long maxDiscountTenge, OffsetDateTime startsAt, OffsetDateTime endsAt, Integer totalLimit,
                                    Integer perUserLimit, Long budgetTenge) {}
}
