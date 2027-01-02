package com.zangar.beauty.promo.domain;

/** What a code does to an amount. {@code indicative}: the price is "from", so the code cannot be applied yet. */
public record PromoQuote(String code, String kind, long orderAmountTenge, long discountTenge, long platformFundedTenge,
                         long businessFundedTenge, long payableTenge, String funding, boolean indicative) {}
