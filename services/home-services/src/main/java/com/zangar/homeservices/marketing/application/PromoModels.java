package com.zangar.homeservices.marketing.application;

import java.time.OffsetDateTime;
import java.util.UUID;

/** Inputs and results of the promo code use cases. */
public final class PromoModels {
    private PromoModels() {}

    public record PromoView(UUID id, String code, String kind, long value, String audienceRule, String serviceCode,
                            UUID partnerId, boolean personal, long minOrderTenge, Long maxDiscountTenge,
                            String startsAt, String endsAt, Integer totalLimit, int perUserLimit, Long budgetTenge,
                            long reservedTenge, long spentTenge, String funding, int platformShareBps, boolean stackable,
                            boolean active, long redemptions, UUID campaignId, String createdAt, String fundingSource) {}

    public record PromoInput(String code, String kind, long value, String audienceRule, String serviceCode, UUID partnerId,
                             String personalSubject, Long minOrderTenge, Long maxDiscountTenge, OffsetDateTime startsAt,
                             OffsetDateTime endsAt, Integer totalLimit, Integer perUserLimit, Long budgetTenge,
                             String funding, Integer platformShareBps, Boolean stackable, UUID campaignId) {}

    public record Quote(String code, String kind, long orderAmountTenge, long discountTenge, long platformFundedTenge,
                        long partnerFundedTenge, long payableTenge, String funding, boolean indicative) {}

    public record RedemptionView(UUID id, UUID promoId, String code, UUID orderId, String status, long orderAmountTenge,
                                 long discountTenge, long platformFundedTenge, long partnerFundedTenge, String createdAt) {}
}
