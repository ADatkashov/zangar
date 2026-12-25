package com.zangar.homeservices.payments.domain;

import java.util.List;
import java.util.function.Function;
import java.util.function.ToIntFunction;

/** What the settlement legs of one intent add up to. */
public record SettlementNet(int partnerPayableTenge, int platformCommissionTenge) {
    public static <T> SettlementNet of(List<T> legs, Function<T, String> kind, ToIntFunction<T> amount) {
        int payable = 0;
        int commission = 0;
        for (T leg : legs) {
            switch (kind.apply(leg)) {
                case "partner_payable" -> payable += amount.applyAsInt(leg);
                case "partner_clawback" -> payable -= amount.applyAsInt(leg);
                case "platform_commission" -> commission += amount.applyAsInt(leg);
                case "commission_reversal" -> commission -= amount.applyAsInt(leg);
                default -> { }
            }
        }
        return new SettlementNet(payable, commission);
    }
}
